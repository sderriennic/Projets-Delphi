{******************************************************************************
 * Dergen.Chart.Render.Vulkan
 *
 * Copyright (C) 2026 Korentin Dergen
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published
 * by the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Lesser
 * General Public License for more details.
 ******************************************************************************}
unit Dergen.Chart.Render.Vulkan;

{ Moteur de rendu Vulkan (Delphi 10.2) pour Dergen.Chart.Render - EXPERIMENTAL, non teste sur GPU

  Principe
    - aucune bibliotheque externe : vulkan-1.dll est chargee dynamiquement (LoadLibrary) et les
      declarations (structures, fonctions) sont ecrites ici ; les deux shaders (sommets / fragments,
      GLSL 450 compiles en SPIR-V) sont integres sous forme de tableaux de mots
    - la geometrie (traits, remplissages, ellipses, arcs, courbes) est triangulee sur le CPU, puis
      dessinee en un seul passage dans une image hors ecran (sur-echantillonnee 2x : anti-aliasing),
      lue en memoire et reduite en un TBitmap 32 bits (alpha premultiplie)
    - le texte est dessine par GDI par-dessus la geometrie de chaque calque (donc toujours au premier plan
      du calque) ; fond, calque statique et calque dynamique sont composes avec AlphaBlend
    - repli automatique sur GDI+ si Vulkan est absent ou si une etape d'initialisation echoue
  Limites connues : un trait translucide est un peu plus dense aux jointures ; texte toujours au-dessus
  de la geometrie du meme calque ; une erreur de pilote peut ne pas etre rattrapee par le repli }

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Types, System.Math, System.Generics.Collections,
  Vcl.Graphics, Vcl.Clipbrd, Vcl.Imaging.pngimage,
  Dergen.Chart.Render, Dergen.Chart.Render.GDIPlus;

type
  TVkVertex = packed record
    X, Y, R, G, B, A: Single;
  end;

  TVkText = class
    X, Y, Angle: Single;
    S: string;
    Font: TFont;
    Color: TColor;
    Rotated: Boolean;
    destructor Destroy; override;
  end;

  TChartRendererVulkan = class(TChartRenderer)
  private
    FFB: TChartRenderer;            { repli GDI+ }
    FUseFB: Boolean;
    FBackdrop: TBitmap;             { reference, non possede }
    FBase, FFrame, FMeasure, FGeo, FTarget: TBitmap;
    FLayer: TChartLayer;
    FBack: TColor;
    FVerts: TList<TVkVertex>;
    FTexts: TObjectList<TVkText>;
    FCol: TVkVertex;
    FGradOn: Boolean;               { degrade en cours : couleur calculee a chaque sommet par Tri }
    FGradFrom, FGradTo: TColor;
    FGradAlpha: Integer;
    FGradX, FGradY, FGradUX, FGradUY, FGradLen: Single;
    procedure AddVertex(AX, AY: Single);
    procedure UseFallback;
    procedure SetCol(AC: TColor; AA: Integer);
    procedure Tri(const AA, AB, AC: TPointF);
    procedure FillPoly(const AP: array of TPointF);
    procedure StrokeSolid(const AQ: TArray<TPointF>; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean; const AStroke: TChartStroke);
    procedure StrokePath(const AP: array of TPointF; AClosed: Boolean; const AStroke: TChartStroke);
    procedure Composite;
    procedure DrawTexts;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
      ABack: TColor); override;
    procedure EndLayer; override;
    procedure Present(ACanvas: TCanvas); override;
    function EngineName: string; override;
    procedure SetBackdrop(ABackdrop: TBitmap); override;
    procedure SaveToFile(const AFileName: string); override;
    procedure CopyToClipboard; override;
    function TextWidth(const AText: string; AFont: TFont): Integer; override;
    function TextHeight(const AText: string; AFont: TFont): Integer; override;
    procedure Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke); override;
    function NativeGradient: Boolean; override;
    procedure GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer; AVertical: Boolean;
      const AStroke: TChartStroke); override;
    procedure GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor; AAlpha: Integer;
      AX1, AY1, AX2, AY2: Single); override;
    procedure Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor); override;
    procedure Polyline(const AP: array of TPointF; const AStroke: TChartStroke); override;
    procedure Polygon(const AP: array of TPointF; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
      const AStroke: TChartStroke); override;
    procedure Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
      const AStroke: TChartStroke); override;
    procedure Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
      const AStroke: TChartStroke); override;
    procedure Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor); override;
    procedure TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont; AColor: TColor;
      AAngleDeg: Single); override;
  end;

implementation

{$POINTERMATH ON}

const
  SS = 2;                                   { sur-echantillonnage }
  VK_FORMAT_B8G8R8A8_UNORM = 44;

  { shaders GLSL 450 -> SPIR-V (glslangValidator -V) }
  VertSpv: array[0..326] of Cardinal = (
    $07230203, $00010000, $0008000B, $0000002D, $00000000, $00020011,
    $00000001, $0006000B, $00000001, $4C534C47, $6474732E, $3035342E,
    $00000000, $0003000E, $00000000, $00000001, $0009000F, $00000000,
    $00000004, $6E69616D, $00000000, $0000000B, $00000021, $00000029,
    $0000002B, $00030003, $00000002, $000001C2, $00040005, $00000004,
    $6E69616D, $00000000, $00030005, $00000009, $0000006E, $00040005,
    $0000000B, $6F506E69, $00000073, $00030005, $0000000D, $00004350,
    $00050006, $0000000D, $00000000, $657A6973, $00000000, $00030005,
    $0000000F, $00006370, $00060005, $0000001F, $505F6C67, $65567265,
    $78657472, $00000000, $00060006, $0000001F, $00000000, $505F6C67,
    $7469736F, $006E6F69, $00070006, $0000001F, $00000001, $505F6C67,
    $746E696F, $657A6953, $00000000, $00070006, $0000001F, $00000002,
    $435F6C67, $4470696C, $61747369, $0065636E, $00070006, $0000001F,
    $00000003, $435F6C67, $446C6C75, $61747369, $0065636E, $00030005,
    $00000021, $00000000, $00040005, $00000029, $6C6F4376, $00000000,
    $00040005, $0000002B, $6F436E69, $0000006C, $00040047, $0000000B,
    $0000001E, $00000000, $00030047, $0000000D, $00000002, $00050048,
    $0000000D, $00000000, $00000023, $00000000, $00030047, $0000001F,
    $00000002, $00050048, $0000001F, $00000000, $0000000B, $00000000,
    $00050048, $0000001F, $00000001, $0000000B, $00000001, $00050048,
    $0000001F, $00000002, $0000000B, $00000003, $00050048, $0000001F,
    $00000003, $0000000B, $00000004, $00040047, $00000029, $0000001E,
    $00000000, $00040047, $0000002B, $0000001E, $00000001, $00020013,
    $00000002, $00030021, $00000003, $00000002, $00030016, $00000006,
    $00000020, $00040017, $00000007, $00000006, $00000002, $00040020,
    $00000008, $00000007, $00000007, $00040020, $0000000A, $00000001,
    $00000007, $0004003B, $0000000A, $0000000B, $00000001, $0003001E,
    $0000000D, $00000007, $00040020, $0000000E, $00000009, $0000000D,
    $0004003B, $0000000E, $0000000F, $00000009, $00040015, $00000010,
    $00000020, $00000001, $0004002B, $00000010, $00000011, $00000000,
    $00040020, $00000012, $00000009, $00000007, $0004002B, $00000006,
    $00000016, $40000000, $0004002B, $00000006, $00000018, $3F800000,
    $00040017, $0000001B, $00000006, $00000004, $00040015, $0000001C,
    $00000020, $00000000, $0004002B, $0000001C, $0000001D, $00000001,
    $0004001C, $0000001E, $00000006, $0000001D, $0006001E, $0000001F,
    $0000001B, $00000006, $0000001E, $0000001E, $00040020, $00000020,
    $00000003, $0000001F, $0004003B, $00000020, $00000021, $00000003,
    $0004002B, $00000006, $00000023, $00000000, $00040020, $00000027,
    $00000003, $0000001B, $0004003B, $00000027, $00000029, $00000003,
    $00040020, $0000002A, $00000001, $0000001B, $0004003B, $0000002A,
    $0000002B, $00000001, $00050036, $00000002, $00000004, $00000000,
    $00000003, $000200F8, $00000005, $0004003B, $00000008, $00000009,
    $00000007, $0004003D, $00000007, $0000000C, $0000000B, $00050041,
    $00000012, $00000013, $0000000F, $00000011, $0004003D, $00000007,
    $00000014, $00000013, $00050088, $00000007, $00000015, $0000000C,
    $00000014, $0005008E, $00000007, $00000017, $00000015, $00000016,
    $00050050, $00000007, $00000019, $00000018, $00000018, $00050083,
    $00000007, $0000001A, $00000017, $00000019, $0003003E, $00000009,
    $0000001A, $0004003D, $00000007, $00000022, $00000009, $00050051,
    $00000006, $00000024, $00000022, $00000000, $00050051, $00000006,
    $00000025, $00000022, $00000001, $00070050, $0000001B, $00000026,
    $00000024, $00000025, $00000023, $00000018, $00050041, $00000027,
    $00000028, $00000021, $00000011, $0003003E, $00000028, $00000026,
    $0004003D, $0000001B, $0000002C, $0000002B, $0003003E, $00000029,
    $0000002C, $000100FD, $00010038);

  FragSpv: array[0..92] of Cardinal = (
    $07230203, $00010000, $0008000B, $0000000D, $00000000, $00020011,
    $00000001, $0006000B, $00000001, $4C534C47, $6474732E, $3035342E,
    $00000000, $0003000E, $00000000, $00000001, $0007000F, $00000004,
    $00000004, $6E69616D, $00000000, $00000009, $0000000B, $00030010,
    $00000004, $00000007, $00030003, $00000002, $000001C2, $00040005,
    $00000004, $6E69616D, $00000000, $00040005, $00000009, $6C6F436F,
    $00000000, $00040005, $0000000B, $6C6F4376, $00000000, $00040047,
    $00000009, $0000001E, $00000000, $00040047, $0000000B, $0000001E,
    $00000000, $00020013, $00000002, $00030021, $00000003, $00000002,
    $00030016, $00000006, $00000020, $00040017, $00000007, $00000006,
    $00000004, $00040020, $00000008, $00000003, $00000007, $0004003B,
    $00000008, $00000009, $00000003, $00040020, $0000000A, $00000001,
    $00000007, $0004003B, $0000000A, $0000000B, $00000001, $00050036,
    $00000002, $00000004, $00000000, $00000003, $000200F8, $00000005,
    $0004003D, $00000007, $0000000C, $0000000B, $0003003E, $00000009,
    $0000000C, $000100FD, $00010038);

type
  { ---- declarations Vulkan minimales (convention stdcall, handles non dispatchables = UInt64) ---- }
  VkResult = Integer;
  VkHandle = UInt64;
  VkPtr = Pointer;

  PVkExtent3D = ^TVkExtent3D;
  TVkExtent3D = record W, H, D: Cardinal; end;
  TVkOffset2D = record X, Y: Integer; end;
  TVkExtent2D = record W, H: Cardinal; end;
  TVkRect2D = record Offset: TVkOffset2D; Extent: TVkExtent2D; end;
  TVkViewport = record X, Y, W, H, MinD, MaxD: Single; end;

  TVkApplicationInfo = record
    sType: Cardinal; pNext: Pointer; pApplicationName: PAnsiChar; applicationVersion: Cardinal;
    pEngineName: PAnsiChar; engineVersion: Cardinal; apiVersion: Cardinal;
  end;
  TVkInstanceCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; pApplicationInfo: Pointer;
    enabledLayerCount: Cardinal; ppEnabledLayerNames: Pointer;
    enabledExtensionCount: Cardinal; ppEnabledExtensionNames: Pointer;
  end;
  TVkDeviceQueueCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; queueFamilyIndex: Cardinal;
    queueCount: Cardinal; pQueuePriorities: PSingle;
  end;
  TVkDeviceCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; queueCreateInfoCount: Cardinal;
    pQueueCreateInfos: Pointer; enabledLayerCount: Cardinal; ppEnabledLayerNames: Pointer;
    enabledExtensionCount: Cardinal; ppEnabledExtensionNames: Pointer; pEnabledFeatures: Pointer;
  end;
  TVkQueueFamilyProperties = record
    queueFlags, queueCount, timestampValidBits, gx, gy, gz: Cardinal;
  end;
  TVkMemoryType = record propertyFlags, heapIndex: Cardinal; end;
  TVkMemoryHeap = record size: UInt64; flags: Cardinal; end;
  TVkPhysicalDeviceMemoryProperties = record
    memoryTypeCount: Cardinal;
    memoryTypes: array[0..31] of TVkMemoryType;
    memoryHeapCount: Cardinal;
    memoryHeaps: array[0..15] of TVkMemoryHeap;
  end;
  TVkMemoryRequirements = record size, alignment: UInt64; memoryTypeBits: Cardinal; end;
  TVkMemoryAllocateInfo = record
    sType: Cardinal; pNext: Pointer; allocationSize: UInt64; memoryTypeIndex: Cardinal;
  end;
  TVkImageCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, imageType, format: Cardinal; extent: TVkExtent3D;
    mipLevels, arrayLayers, samples, tiling, usage, sharingMode, queueFamilyIndexCount: Cardinal;
    pQueueFamilyIndices: Pointer; initialLayout: Cardinal;
  end;
  TVkImageViewCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; image: VkHandle; viewType, format: Cardinal;
    cr, cg, cb, ca: Cardinal;
    aspectMask, baseMipLevel, levelCount, baseArrayLayer, layerCount: Cardinal;
  end;
  TVkBufferCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; size: UInt64; usage, sharingMode,
    queueFamilyIndexCount: Cardinal; pQueueFamilyIndices: Pointer;
  end;
  TVkAttachmentDescription = record
    flags, format, samples, loadOp, storeOp, stencilLoadOp, stencilStoreOp, initialLayout,
    finalLayout: Cardinal;
  end;
  TVkAttachmentReference = record attachment, layout: Cardinal; end;
  TVkSubpassDescription = record
    flags, pipelineBindPoint, inputAttachmentCount: Cardinal; pInputAttachments: Pointer;
    colorAttachmentCount: Cardinal; pColorAttachments, pResolveAttachments,
    pDepthStencilAttachment: Pointer; preserveAttachmentCount: Cardinal; pPreserveAttachments: Pointer;
  end;
  TVkSubpassDependency = record
    srcSubpass, dstSubpass, srcStageMask, dstStageMask, srcAccessMask, dstAccessMask,
    dependencyFlags: Cardinal;
  end;
  TVkRenderPassCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, attachmentCount: Cardinal; pAttachments: Pointer;
    subpassCount: Cardinal; pSubpasses: Pointer; dependencyCount: Cardinal; pDependencies: Pointer;
  end;
  TVkFramebufferCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; renderPass: VkHandle;
    attachmentCount: Cardinal; pAttachments: Pointer; width, height, layers: Cardinal;
  end;
  TVkShaderModuleCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; codeSize: NativeUInt; pCode: Pointer;
  end;
  TVkPipelineShaderStageCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, stage: Cardinal; module: VkHandle; pName: PAnsiChar;
    pSpecializationInfo: Pointer;
  end;
  TVkVertexInputBindingDescription = record binding, stride, inputRate: Cardinal; end;
  TVkVertexInputAttributeDescription = record location, binding, format, offset: Cardinal; end;
  TVkPipelineVertexInputStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, vertexBindingDescriptionCount: Cardinal;
    pVertexBindingDescriptions: Pointer; vertexAttributeDescriptionCount: Cardinal;
    pVertexAttributeDescriptions: Pointer;
  end;
  TVkPipelineInputAssemblyStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, topology, primitiveRestartEnable: Cardinal;
  end;
  TVkPipelineViewportStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, viewportCount: Cardinal; pViewports: Pointer;
    scissorCount: Cardinal; pScissors: Pointer;
  end;
  TVkPipelineRasterizationStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, depthClampEnable, rasterizerDiscardEnable, polygonMode,
    cullMode, frontFace, depthBiasEnable: Cardinal;
    depthBiasConstantFactor, depthBiasClamp, depthBiasSlopeFactor, lineWidth: Single;
  end;
  TVkPipelineMultisampleStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, rasterizationSamples, sampleShadingEnable: Cardinal;
    minSampleShading: Single; pSampleMask: Pointer; alphaToCoverageEnable, alphaToOneEnable: Cardinal;
  end;
  TVkPipelineColorBlendAttachmentState = record
    blendEnable, srcColorBlendFactor, dstColorBlendFactor, colorBlendOp, srcAlphaBlendFactor,
    dstAlphaBlendFactor, alphaBlendOp, colorWriteMask: Cardinal;
  end;
  TVkPipelineColorBlendStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, logicOpEnable, logicOp, attachmentCount: Cardinal;
    pAttachments: Pointer; blendConstants: array[0..3] of Single;
  end;
  TVkPipelineDynamicStateCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, dynamicStateCount: Cardinal; pDynamicStates: Pointer;
  end;
  TVkPushConstantRange = record stageFlags, offset, size: Cardinal; end;
  TVkPipelineLayoutCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, setLayoutCount: Cardinal; pSetLayouts: Pointer;
    pushConstantRangeCount: Cardinal; pPushConstantRanges: Pointer;
  end;
  TVkGraphicsPipelineCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, stageCount: Cardinal; pStages, pVertexInputState,
    pInputAssemblyState, pTessellationState, pViewportState, pRasterizationState,
    pMultisampleState, pDepthStencilState, pColorBlendState, pDynamicState: Pointer;
    layout, renderPass: VkHandle; subpass: Cardinal; basePipelineHandle: VkHandle;
    basePipelineIndex: Integer;
  end;
  TVkCommandPoolCreateInfo = record
    sType: Cardinal; pNext: Pointer; flags, queueFamilyIndex: Cardinal;
  end;
  TVkCommandBufferAllocateInfo = record
    sType: Cardinal; pNext: Pointer; commandPool: VkHandle; level, commandBufferCount: Cardinal;
  end;
  TVkCommandBufferBeginInfo = record
    sType: Cardinal; pNext: Pointer; flags: Cardinal; pInheritanceInfo: Pointer;
  end;
  TVkClearValue = record c: array[0..3] of Single; end;
  TVkRenderPassBeginInfo = record
    sType: Cardinal; pNext: Pointer; renderPass, framebuffer: VkHandle; renderArea: TVkRect2D;
    clearValueCount: Cardinal; pClearValues: Pointer;
  end;
  TVkBufferImageCopy = record
    bufferOffset: UInt64; bufferRowLength, bufferImageHeight: Cardinal;
    aspectMask, mipLevel, baseArrayLayer, layerCount: Cardinal;
    ox, oy, oz: Integer; ew, eh, ed: Cardinal;
  end;
  TVkSubmitInfo = record
    sType: Cardinal; pNext: Pointer; waitSemaphoreCount: Cardinal; pWaitSemaphores,
    pWaitDstStageMask: Pointer; commandBufferCount: Cardinal; pCommandBuffers: Pointer;
    signalSemaphoreCount: Cardinal; pSignalSemaphores: Pointer;
  end;
  TVkFenceCreateInfo = record sType: Cardinal; pNext: Pointer; flags: Cardinal; end;

  { fonctions }
  TvkGetInstanceProcAddr = function(AInst: Pointer; AName: PAnsiChar): Pointer; stdcall;
  TvkCreateInstance = function(var ACI: TVkInstanceCreateInfo; AAlloc: Pointer; out AInst: Pointer): VkResult; stdcall;
  TvkDestroyInstance = procedure(AInst: Pointer; AAlloc: Pointer); stdcall;
  TvkEnumeratePhysicalDevices = function(AInst: Pointer; var ACount: Cardinal; ADevs: Pointer): VkResult; stdcall;
  TvkGetPhysicalDeviceQueueFamilyProperties = procedure(ADev: Pointer; var ACount: Cardinal; AProps: Pointer); stdcall;
  TvkGetPhysicalDeviceMemoryProperties = procedure(ADev: Pointer; var AProps: TVkPhysicalDeviceMemoryProperties); stdcall;
  TvkCreateDevice = function(APhys: Pointer; var ACI: TVkDeviceCreateInfo; AAlloc: Pointer; out ADev: Pointer): VkResult; stdcall;
  TvkGetDeviceProcAddr = function(ADev: Pointer; AName: PAnsiChar): Pointer; stdcall;
  TvkDestroyDevice = procedure(ADev: Pointer; AAlloc: Pointer); stdcall;
  TvkGetDeviceQueue = procedure(ADev: Pointer; AFamily, AIndex: Cardinal; out AQueue: Pointer); stdcall;
  TvkQueueSubmit = function(AQueue: Pointer; ACount: Cardinal; var ASubmit: TVkSubmitInfo; AFence: VkHandle): VkResult; stdcall;
  TvkDeviceWaitIdle = function(ADev: Pointer): VkResult; stdcall;
  TvkAllocateMemory = function(ADev: Pointer; var AI: TVkMemoryAllocateInfo; AAlloc: Pointer; out AMem: VkHandle): VkResult; stdcall;
  TvkFreeMemory = procedure(ADev: Pointer; AMem: VkHandle; AAlloc: Pointer); stdcall;
  TvkMapMemory = function(ADev: Pointer; AMem: VkHandle; AOffset, ASize: UInt64; AFlags: Cardinal; out AData: Pointer): VkResult; stdcall;
  TvkUnmapMemory = procedure(ADev: Pointer; AMem: VkHandle); stdcall;
  TvkCreateFence = function(ADev: Pointer; var ACI: TVkFenceCreateInfo; AAlloc: Pointer; out AF: VkHandle): VkResult; stdcall;
  TvkDestroyFence = procedure(ADev: Pointer; AF: VkHandle; AAlloc: Pointer); stdcall;
  TvkWaitForFences = function(ADev: Pointer; ACount: Cardinal; var AFences: VkHandle; AWaitAll: Cardinal; ATimeout: UInt64): VkResult; stdcall;
  TvkResetFences = function(ADev: Pointer; ACount: Cardinal; var AFences: VkHandle): VkResult; stdcall;
  TvkCreateBuffer = function(ADev: Pointer; var ACI: TVkBufferCreateInfo; AAlloc: Pointer; out AB: VkHandle): VkResult; stdcall;
  TvkDestroyBuffer = procedure(ADev: Pointer; AB: VkHandle; AAlloc: Pointer); stdcall;
  TvkGetBufferMemoryRequirements = procedure(ADev: Pointer; AB: VkHandle; out AResult: TVkMemoryRequirements); stdcall;
  TvkBindBufferMemory = function(ADev: Pointer; AB, AMem: VkHandle; AOffset: UInt64): VkResult; stdcall;
  TvkCreateImage = function(ADev: Pointer; var ACI: TVkImageCreateInfo; AAlloc: Pointer; out AIndex: VkHandle): VkResult; stdcall;
  TvkDestroyImage = procedure(ADev: Pointer; AIndex: VkHandle; AAlloc: Pointer); stdcall;
  TvkGetImageMemoryRequirements = procedure(ADev: Pointer; AIndex: VkHandle; out AResult: TVkMemoryRequirements); stdcall;
  TvkBindImageMemory = function(ADev: Pointer; AIndex, AMem: VkHandle; AOffset: UInt64): VkResult; stdcall;
  TvkCreateImageView = function(ADev: Pointer; var ACI: TVkImageViewCreateInfo; AAlloc: Pointer; out AValue: VkHandle): VkResult; stdcall;
  TvkDestroyImageView = procedure(ADev: Pointer; AValue: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreateShaderModule = function(ADev: Pointer; var ACI: TVkShaderModuleCreateInfo; AAlloc: Pointer; out AM: VkHandle): VkResult; stdcall;
  TvkDestroyShaderModule = procedure(ADev: Pointer; AM: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreatePipelineLayout = function(ADev: Pointer; var ACI: TVkPipelineLayoutCreateInfo; AAlloc: Pointer; out AL: VkHandle): VkResult; stdcall;
  TvkDestroyPipelineLayout = procedure(ADev: Pointer; AL: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreateRenderPass = function(ADev: Pointer; var ACI: TVkRenderPassCreateInfo; AAlloc: Pointer; out ARP: VkHandle): VkResult; stdcall;
  TvkDestroyRenderPass = procedure(ADev: Pointer; ARP: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreateGraphicsPipelines = function(ADev: Pointer; ACache: VkHandle; ACount: Cardinal; var ACI: TVkGraphicsPipelineCreateInfo; AAlloc: Pointer; out AP: VkHandle): VkResult; stdcall;
  TvkDestroyPipeline = procedure(ADev: Pointer; AP: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreateFramebuffer = function(ADev: Pointer; var ACI: TVkFramebufferCreateInfo; AAlloc: Pointer; out AFB: VkHandle): VkResult; stdcall;
  TvkDestroyFramebuffer = procedure(ADev: Pointer; AFB: VkHandle; AAlloc: Pointer); stdcall;
  TvkCreateCommandPool = function(ADev: Pointer; var ACI: TVkCommandPoolCreateInfo; AAlloc: Pointer; out AP: VkHandle): VkResult; stdcall;
  TvkDestroyCommandPool = procedure(ADev: Pointer; AP: VkHandle; AAlloc: Pointer); stdcall;
  TvkAllocateCommandBuffers = function(ADev: Pointer; var AI: TVkCommandBufferAllocateInfo; out ACB: Pointer): VkResult; stdcall;
  TvkBeginCommandBuffer = function(ACB: Pointer; var ABI: TVkCommandBufferBeginInfo): VkResult; stdcall;
  TvkEndCommandBuffer = function(ACB: Pointer): VkResult; stdcall;
  TvkResetCommandBuffer = function(ACB: Pointer; AFlags: Cardinal): VkResult; stdcall;
  TvkCmdBeginRenderPass = procedure(ACB: Pointer; var ABI: TVkRenderPassBeginInfo; AContents: Cardinal); stdcall;
  TvkCmdEndRenderPass = procedure(ACB: Pointer); stdcall;
  TvkCmdBindPipeline = procedure(ACB: Pointer; ABindPoint: Cardinal; AP: VkHandle); stdcall;
  TvkCmdBindVertexBuffers = procedure(ACB: Pointer; AFirst, ACount: Cardinal; var ABuffers: VkHandle; var AOffsets: UInt64); stdcall;
  TvkCmdPushConstants = procedure(ACB: Pointer; ALayout: VkHandle; AStages, AOffset, ASize: Cardinal; AValues: Pointer); stdcall;
  TvkCmdSetViewport = procedure(ACB: Pointer; AFirst, ACount: Cardinal; var AVP: TVkViewport); stdcall;
  TvkCmdSetScissor = procedure(ACB: Pointer; AFirst, ACount: Cardinal; var AResult: TVkRect2D); stdcall;
  TvkCmdDraw = procedure(ACB: Pointer; AVertexCount, AInstanceCount, AFirstVertex, AFirstInstance: Cardinal); stdcall;
  TvkCmdCopyImageToBuffer = procedure(ACB: Pointer; AImg: VkHandle; ALayout: Cardinal; ABuf: VkHandle; ACount: Cardinal; var ARegion: TVkBufferImageCopy); stdcall;

  EVulkan = class(Exception);

  { contexte Vulkan partage par tous les moteurs (cree a la demande) }
  TVkShared = class
  public
    Lib: HMODULE;
    Inst, Phys, Dev, Queue, CmdBuf: Pointer;
    Family: Cardinal;
    MemProps: TVkPhysicalDeviceMemoryProperties;
    Pool, RenderPass, PipeLayout, Pipeline, Fence, ShVert, ShFrag: VkHandle;
    { cible hors ecran }
    Img, ImgMem, ImgView, Frame, RbBuf, RbMem, VbBuf, VbMem: VkHandle;
    TW, TH: Integer;
    RbPtr, VbPtr: Pointer;
    VbCap: Integer;
    GetDevProc: TvkGetDeviceProcAddr;
    DestroyInstance: TvkDestroyInstance;
    DestroyDevice: TvkDestroyDevice;
    QueueSubmit: TvkQueueSubmit;
    DeviceWaitIdle: TvkDeviceWaitIdle;
    AllocateMemory: TvkAllocateMemory;
    FreeMemory: TvkFreeMemory;
    MapMemory: TvkMapMemory;
    UnmapMemory: TvkUnmapMemory;
    CreateFence: TvkCreateFence;
    DestroyFence: TvkDestroyFence;
    WaitForFences: TvkWaitForFences;
    ResetFences: TvkResetFences;
    CreateBuffer: TvkCreateBuffer;
    DestroyBuffer: TvkDestroyBuffer;
    GetBufferReq: TvkGetBufferMemoryRequirements;
    BindBufferMemory: TvkBindBufferMemory;
    CreateImage: TvkCreateImage;
    DestroyImage: TvkDestroyImage;
    GetImageReq: TvkGetImageMemoryRequirements;
    BindImageMemory: TvkBindImageMemory;
    CreateImageView: TvkCreateImageView;
    DestroyImageView: TvkDestroyImageView;
    CreateShaderModule: TvkCreateShaderModule;
    DestroyShaderModule: TvkDestroyShaderModule;
    CreatePipelineLayout: TvkCreatePipelineLayout;
    DestroyPipelineLayout: TvkDestroyPipelineLayout;
    CreateRenderPass: TvkCreateRenderPass;
    DestroyRenderPass: TvkDestroyRenderPass;
    CreateGraphicsPipelines: TvkCreateGraphicsPipelines;
    DestroyPipeline: TvkDestroyPipeline;
    CreateFramebuffer: TvkCreateFramebuffer;
    DestroyFramebuffer: TvkDestroyFramebuffer;
    CreateCommandPool: TvkCreateCommandPool;
    DestroyCommandPool: TvkDestroyCommandPool;
    AllocateCommandBuffers: TvkAllocateCommandBuffers;
    BeginCommandBuffer: TvkBeginCommandBuffer;
    EndCommandBuffer: TvkEndCommandBuffer;
    ResetCommandBuffer: TvkResetCommandBuffer;
    CmdBeginRenderPass: TvkCmdBeginRenderPass;
    CmdEndRenderPass: TvkCmdEndRenderPass;
    CmdBindPipeline: TvkCmdBindPipeline;
    CmdBindVertexBuffers: TvkCmdBindVertexBuffers;
    CmdPushConstants: TvkCmdPushConstants;
    CmdSetViewport: TvkCmdSetViewport;
    CmdSetScissor: TvkCmdSetScissor;
    CmdDraw: TvkCmdDraw;
    CmdCopyImageToBuffer: TvkCmdCopyImageToBuffer;
    constructor Create;
    destructor Destroy; override;
    procedure Init;
    procedure FreeTarget;
    procedure EnsureTarget(AW, AH: Integer);
    procedure EnsureVertexBuffer(ACount: Integer);
    procedure Check(AResult: VkResult; const AWhat: string);
    function MemType(ABits, AProps: Cardinal): Cardinal;
    function Fn(const AName: AnsiString): Pointer;
    { dessine les sommets (triangles) dans la cible et recopie le resultat (BGRA premultiplie, SS x SS) }
    procedure Render(const AVerts: TList<TVkVertex>; AW, AH: Integer; out APixels: PByte);
  end;

var
  Shared: TVkShared;
  SharedRefs: Integer;

function AcquireShared: TVkShared;
begin
  if Shared = nil then
  begin
    Shared := TVkShared.Create;
    try
      Shared.Init;
    except
      FreeAndNil(Shared);
      raise;
    end;
  end;
  Inc(SharedRefs);
  Result := Shared;
end;

procedure ReleaseShared;
begin
  Dec(SharedRefs);
  if (SharedRefs <= 0) and Assigned(Shared) then
  begin
    FreeAndNil(Shared);
    SharedRefs := 0;
  end;
end;

{ TVkText }

destructor TVkText.Destroy;
begin
  Font.Free;
  inherited Destroy;
end;

{ TVkShared }

constructor TVkShared.Create;
begin
  inherited Create;
end;

procedure TVkShared.Check(AResult: VkResult; const AWhat: string);
begin
  if AResult < 0 then raise EVulkan.CreateFmt('Vulkan : %s (code %d)', [AWhat, AResult]);
end;

function TVkShared.Fn(const AName: AnsiString): Pointer;
begin
  Result := GetDevProc(Dev, PAnsiChar(AName));
  if Result = nil then raise EVulkan.Create('Vulkan : fonction absente ' + string(AName));
end;

function TVkShared.MemType(ABits, AProps: Cardinal): Cardinal;
var
  I: Cardinal;
begin
  for I := 0 to MemProps.memoryTypeCount - 1 do
    if ((ABits shr I) and 1 = 1) and ((MemProps.memoryTypes[I].propertyFlags and AProps) = AProps) then
      Exit(I);
  raise EVulkan.Create('Vulkan : type de memoire introuvable');
end;

procedure TVkShared.Init;
var
  GIP: TvkGetInstanceProcAddr;
  CreateInst: TvkCreateInstance;
  EnumPhys: TvkEnumeratePhysicalDevices;
  GetQF: TvkGetPhysicalDeviceQueueFamilyProperties;
  GetMP: TvkGetPhysicalDeviceMemoryProperties;
  CreateDev: TvkCreateDevice;
  GetQueue: TvkGetDeviceQueue;
  AI: TVkApplicationInfo;
  II: TVkInstanceCreateInfo;
  Cnt, I, N, K: Cardinal;
  Devs: array[0..15] of Pointer;
  QFs: array[0..31] of TVkQueueFamilyProperties;
  Prio: Single;
  QCI: TVkDeviceQueueCreateInfo;
  DCI: TVkDeviceCreateInfo;
  PoolCI: TVkCommandPoolCreateInfo;
  CBA: TVkCommandBufferAllocateInfo;
  FCI: TVkFenceCreateInfo;
  SMI: TVkShaderModuleCreateInfo;
  Att: TVkAttachmentDescription;
  Ref: TVkAttachmentReference;
  Sub: TVkSubpassDescription;
  Deps: array[0..1] of TVkSubpassDependency;
  RPI: TVkRenderPassCreateInfo;
  PCR: TVkPushConstantRange;
  PLI: TVkPipelineLayoutCreateInfo;
  Stages: array[0..1] of TVkPipelineShaderStageCreateInfo;
  Bind: TVkVertexInputBindingDescription;
  Attrs: array[0..1] of TVkVertexInputAttributeDescription;
  VI: TVkPipelineVertexInputStateCreateInfo;
  IA: TVkPipelineInputAssemblyStateCreateInfo;
  VS: TVkPipelineViewportStateCreateInfo;
  RS: TVkPipelineRasterizationStateCreateInfo;
  MS: TVkPipelineMultisampleStateCreateInfo;
  CBA1: TVkPipelineColorBlendAttachmentState;
  CB: TVkPipelineColorBlendStateCreateInfo;
  DynS: array[0..1] of Cardinal;
  DS: TVkPipelineDynamicStateCreateInfo;
  GPI: TVkGraphicsPipelineCreateInfo;
  GotQ: Boolean;
begin
  Lib := LoadLibrary('vulkan-1.dll');
  if Lib = 0 then raise EVulkan.Create('vulkan-1.dll introuvable');
  GIP := GetProcAddress(Lib, 'vkGetInstanceProcAddr');
  if not Assigned(GIP) then raise EVulkan.Create('vkGetInstanceProcAddr absent');
  CreateInst := GIP(nil, 'vkCreateInstance');
  if not Assigned(CreateInst) then raise EVulkan.Create('vkCreateInstance absent');
  FillChar(AI, SizeOf(AI), 0);
  AI.sType := 0;
  AI.pApplicationName := 'Dergen.Chart';
  AI.pEngineName := 'Dergen.Chart';
  AI.apiVersion := 1 shl 22;                       { Vulkan 1.0 }
  FillChar(II, SizeOf(II), 0);
  II.sType := 1;
  II.pApplicationInfo := @AI;
  Check(CreateInst(II, nil, Inst), 'vkCreateInstance');
  DestroyInstance := GIP(Inst, 'vkDestroyInstance');
  EnumPhys := GIP(Inst, 'vkEnumeratePhysicalDevices');
  GetQF := GIP(Inst, 'vkGetPhysicalDeviceQueueFamilyProperties');
  GetMP := GIP(Inst, 'vkGetPhysicalDeviceMemoryProperties');
  CreateDev := GIP(Inst, 'vkCreateDevice');
  GetDevProc := GIP(Inst, 'vkGetDeviceProcAddr');
  if not (Assigned(EnumPhys) and Assigned(GetQF) and Assigned(GetMP) and Assigned(CreateDev) and
          Assigned(GetDevProc)) then
    raise EVulkan.Create('fonctions d''instance absentes');
  Cnt := 0;
  Check(EnumPhys(Inst, Cnt, nil), 'vkEnumeratePhysicalDevices');
  if Cnt = 0 then raise EVulkan.Create('aucun peripherique Vulkan');
  if Cnt > 16 then Cnt := 16;
  Check(EnumPhys(Inst, Cnt, @Devs[0]), 'vkEnumeratePhysicalDevices');
  { premier peripherique offrant une file graphique }
  GotQ := False;
  for I := 0 to Cnt - 1 do
  begin
    Phys := Devs[I];
    Family := 0;
    N := 32;
    GetQF(Phys, N, @QFs[0]);
    for K := 0 to Integer(N) - 1 do
      if (QFs[K].queueFlags and 1) <> 0 then      { VK_QUEUE_GRAPHICS_BIT }
      begin
        Family := K;
        GotQ := True;
        Break;
      end;
    if GotQ then Break;
  end;
  if not GotQ then raise EVulkan.Create('aucune file graphique');
  GetMP(Phys, MemProps);
  Prio := 1.0;
  FillChar(QCI, SizeOf(QCI), 0);
  QCI.sType := 2;
  QCI.queueFamilyIndex := Family;
  QCI.queueCount := 1;
  QCI.pQueuePriorities := @Prio;
  FillChar(DCI, SizeOf(DCI), 0);
  DCI.sType := 3;
  DCI.queueCreateInfoCount := 1;
  DCI.pQueueCreateInfos := @QCI;
  Check(CreateDev(Phys, DCI, nil, Dev), 'vkCreateDevice');
  DestroyDevice := Fn('vkDestroyDevice');
  GetQueue := Fn('vkGetDeviceQueue');
  GetQueue(Dev, Family, 0, Queue);
  QueueSubmit := Fn('vkQueueSubmit');
  DeviceWaitIdle := Fn('vkDeviceWaitIdle');
  AllocateMemory := Fn('vkAllocateMemory');
  FreeMemory := Fn('vkFreeMemory');
  MapMemory := Fn('vkMapMemory');
  UnmapMemory := Fn('vkUnmapMemory');
  CreateFence := Fn('vkCreateFence');
  DestroyFence := Fn('vkDestroyFence');
  WaitForFences := Fn('vkWaitForFences');
  ResetFences := Fn('vkResetFences');
  CreateBuffer := Fn('vkCreateBuffer');
  DestroyBuffer := Fn('vkDestroyBuffer');
  GetBufferReq := Fn('vkGetBufferMemoryRequirements');
  BindBufferMemory := Fn('vkBindBufferMemory');
  CreateImage := Fn('vkCreateImage');
  DestroyImage := Fn('vkDestroyImage');
  GetImageReq := Fn('vkGetImageMemoryRequirements');
  BindImageMemory := Fn('vkBindImageMemory');
  CreateImageView := Fn('vkCreateImageView');
  DestroyImageView := Fn('vkDestroyImageView');
  CreateShaderModule := Fn('vkCreateShaderModule');
  DestroyShaderModule := Fn('vkDestroyShaderModule');
  CreatePipelineLayout := Fn('vkCreatePipelineLayout');
  DestroyPipelineLayout := Fn('vkDestroyPipelineLayout');
  CreateRenderPass := Fn('vkCreateRenderPass');
  DestroyRenderPass := Fn('vkDestroyRenderPass');
  CreateGraphicsPipelines := Fn('vkCreateGraphicsPipelines');
  DestroyPipeline := Fn('vkDestroyPipeline');
  CreateFramebuffer := Fn('vkCreateFramebuffer');
  DestroyFramebuffer := Fn('vkDestroyFramebuffer');
  CreateCommandPool := Fn('vkCreateCommandPool');
  DestroyCommandPool := Fn('vkDestroyCommandPool');
  AllocateCommandBuffers := Fn('vkAllocateCommandBuffers');
  BeginCommandBuffer := Fn('vkBeginCommandBuffer');
  EndCommandBuffer := Fn('vkEndCommandBuffer');
  ResetCommandBuffer := Fn('vkResetCommandBuffer');
  CmdBeginRenderPass := Fn('vkCmdBeginRenderPass');
  CmdEndRenderPass := Fn('vkCmdEndRenderPass');
  CmdBindPipeline := Fn('vkCmdBindPipeline');
  CmdBindVertexBuffers := Fn('vkCmdBindVertexBuffers');
  CmdPushConstants := Fn('vkCmdPushConstants');
  CmdSetViewport := Fn('vkCmdSetViewport');
  CmdSetScissor := Fn('vkCmdSetScissor');
  CmdDraw := Fn('vkCmdDraw');
  CmdCopyImageToBuffer := Fn('vkCmdCopyImageToBuffer');
  { commandes }
  FillChar(PoolCI, SizeOf(PoolCI), 0);
  PoolCI.sType := 39;
  PoolCI.flags := 2;                                { RESET_COMMAND_BUFFER }
  PoolCI.queueFamilyIndex := Family;
  Check(CreateCommandPool(Dev, PoolCI, nil, Pool), 'vkCreateCommandPool');
  FillChar(CBA, SizeOf(CBA), 0);
  CBA.sType := 40;
  CBA.commandPool := Pool;
  CBA.level := 0;
  CBA.commandBufferCount := 1;
  Check(AllocateCommandBuffers(Dev, CBA, CmdBuf), 'vkAllocateCommandBuffers');
  FillChar(FCI, SizeOf(FCI), 0);
  FCI.sType := 8;
  Check(CreateFence(Dev, FCI, nil, Fence), 'vkCreateFence');
  { shaders }
  FillChar(SMI, SizeOf(SMI), 0);
  SMI.sType := 16;
  SMI.codeSize := SizeOf(VertSpv);
  SMI.pCode := @VertSpv[0];
  Check(CreateShaderModule(Dev, SMI, nil, ShVert), 'shader sommets');
  SMI.codeSize := SizeOf(FragSpv);
  SMI.pCode := @FragSpv[0];
  Check(CreateShaderModule(Dev, SMI, nil, ShFrag), 'shader fragments');
  { passe de rendu : 1 attachement couleur, efface puis range, fini en TRANSFER_SRC }
  FillChar(Att, SizeOf(Att), 0);
  Att.format := VK_FORMAT_B8G8R8A8_UNORM;
  Att.samples := 1;
  Att.loadOp := 1;                                  { CLEAR }
  Att.storeOp := 0;                                 { STORE }
  Att.stencilLoadOp := 2;                           { DONT_CARE }
  Att.stencilStoreOp := 1;                          { DONT_CARE }
  Att.initialLayout := 0;                           { UNDEFINED }
  Att.finalLayout := 6;                             { TRANSFER_SRC_OPTIMAL }
  Ref.attachment := 0;
  Ref.layout := 2;                                  { COLOR_ATTACHMENT_OPTIMAL }
  FillChar(Sub, SizeOf(Sub), 0);
  Sub.pipelineBindPoint := 0;
  Sub.colorAttachmentCount := 1;
  Sub.pColorAttachments := @Ref;
  FillChar(Deps, SizeOf(Deps), 0);
  Deps[0].srcSubpass := $FFFFFFFF;
  Deps[0].dstSubpass := 0;
  Deps[0].srcStageMask := $400;                     { COLOR_ATTACHMENT_OUTPUT }
  Deps[0].dstStageMask := $400;
  Deps[0].dstAccessMask := $100;                    { COLOR_ATTACHMENT_WRITE }
  Deps[1].srcSubpass := 0;
  Deps[1].dstSubpass := $FFFFFFFF;
  Deps[1].srcStageMask := $400;
  Deps[1].dstStageMask := $1000;                    { TRANSFER }
  Deps[1].srcAccessMask := $100;
  Deps[1].dstAccessMask := $800;                    { TRANSFER_READ }
  FillChar(RPI, SizeOf(RPI), 0);
  RPI.sType := 38;
  RPI.attachmentCount := 1;
  RPI.pAttachments := @Att;
  RPI.subpassCount := 1;
  RPI.pSubpasses := @Sub;
  RPI.dependencyCount := 2;
  RPI.pDependencies := @Deps[0];
  Check(CreateRenderPass(Dev, RPI, nil, RenderPass), 'vkCreateRenderPass');
  { pipeline }
  PCR.stageFlags := 1;                              { VERTEX }
  PCR.offset := 0;
  PCR.size := 8;
  FillChar(PLI, SizeOf(PLI), 0);
  PLI.sType := 30;
  PLI.pushConstantRangeCount := 1;
  PLI.pPushConstantRanges := @PCR;
  Check(CreatePipelineLayout(Dev, PLI, nil, PipeLayout), 'vkCreatePipelineLayout');
  FillChar(Stages, SizeOf(Stages), 0);
  Stages[0].sType := 18;
  Stages[0].stage := 1;                             { VERTEX }
  Stages[0].module := ShVert;
  Stages[0].pName := 'main';
  Stages[1].sType := 18;
  Stages[1].stage := $10;                           { FRAGMENT }
  Stages[1].module := ShFrag;
  Stages[1].pName := 'main';
  Bind.binding := 0;
  Bind.stride := SizeOf(TVkVertex);
  Bind.inputRate := 0;
  Attrs[0].location := 0;
  Attrs[0].binding := 0;
  Attrs[0].format := 103;                           { R32G32_SFLOAT }
  Attrs[0].offset := 0;
  Attrs[1].location := 1;
  Attrs[1].binding := 0;
  Attrs[1].format := 109;                           { R32G32B32A32_SFLOAT }
  Attrs[1].offset := 8;
  FillChar(VI, SizeOf(VI), 0);
  VI.sType := 19;
  VI.vertexBindingDescriptionCount := 1;
  VI.pVertexBindingDescriptions := @Bind;
  VI.vertexAttributeDescriptionCount := 2;
  VI.pVertexAttributeDescriptions := @Attrs[0];
  FillChar(IA, SizeOf(IA), 0);
  IA.sType := 20;
  IA.topology := 3;                                 { TRIANGLE_LIST }
  FillChar(VS, SizeOf(VS), 0);
  VS.sType := 22;
  VS.viewportCount := 1;
  VS.scissorCount := 1;                             { dynamiques }
  FillChar(RS, SizeOf(RS), 0);
  RS.sType := 23;
  RS.polygonMode := 0;                              { FILL }
  RS.cullMode := 0;                                 { NONE }
  RS.frontFace := 0;
  RS.lineWidth := 1.0;
  FillChar(MS, SizeOf(MS), 0);
  MS.sType := 24;
  MS.rasterizationSamples := 1;
  CBA1.blendEnable := 1;
  CBA1.srcColorBlendFactor := 6;                    { SRC_ALPHA }
  CBA1.dstColorBlendFactor := 7;                    { ONE_MINUS_SRC_ALPHA }
  CBA1.colorBlendOp := 0;                           { ADD }
  CBA1.srcAlphaBlendFactor := 1;                    { ONE }
  CBA1.dstAlphaBlendFactor := 7;
  CBA1.alphaBlendOp := 0;
  CBA1.colorWriteMask := $F;
  FillChar(CB, SizeOf(CB), 0);
  CB.sType := 26;
  CB.attachmentCount := 1;
  CB.pAttachments := @CBA1;
  DynS[0] := 0;                                     { VIEWPORT }
  DynS[1] := 1;                                     { SCISSOR }
  FillChar(DS, SizeOf(DS), 0);
  DS.sType := 27;
  DS.dynamicStateCount := 2;
  DS.pDynamicStates := @DynS[0];
  FillChar(GPI, SizeOf(GPI), 0);
  GPI.sType := 28;
  GPI.stageCount := 2;
  GPI.pStages := @Stages[0];
  GPI.pVertexInputState := @VI;
  GPI.pInputAssemblyState := @IA;
  GPI.pViewportState := @VS;
  GPI.pRasterizationState := @RS;
  GPI.pMultisampleState := @MS;
  GPI.pColorBlendState := @CB;
  GPI.pDynamicState := @DS;
  GPI.layout := PipeLayout;
  GPI.renderPass := RenderPass;
  GPI.subpass := 0;
  GPI.basePipelineIndex := -1;
  Check(CreateGraphicsPipelines(Dev, 0, 1, GPI, nil, Pipeline), 'vkCreateGraphicsPipelines');
end;

procedure TVkShared.FreeTarget;
begin
  if Dev = nil then Exit;
  DeviceWaitIdle(Dev);
  if RbPtr <> nil then UnmapMemory(Dev, RbMem);
  RbPtr := nil;
  if Frame <> 0 then DestroyFramebuffer(Dev, Frame, nil);
  if ImgView <> 0 then DestroyImageView(Dev, ImgView, nil);
  if Img <> 0 then DestroyImage(Dev, Img, nil);
  if ImgMem <> 0 then FreeMemory(Dev, ImgMem, nil);
  if RbBuf <> 0 then DestroyBuffer(Dev, RbBuf, nil);
  if RbMem <> 0 then FreeMemory(Dev, RbMem, nil);
  Frame := 0; ImgView := 0; Img := 0; ImgMem := 0; RbBuf := 0; RbMem := 0;
  TW := 0;
  TH := 0;
end;

procedure TVkShared.EnsureTarget(AW, AH: Integer);
var
  ICI: TVkImageCreateInfo;
  Req: TVkMemoryRequirements;
  MAI: TVkMemoryAllocateInfo;
  IVC: TVkImageViewCreateInfo;
  FBI: TVkFramebufferCreateInfo;
  BCI: TVkBufferCreateInfo;
begin
  { la cible ne fait que grandir : un calque plus petit utilise une partie de l'image (zone de rendu) }
  if (Img <> 0) and (AW <= TW) and (AH <= TH) then Exit;
  AW := Max(AW, TW);
  AH := Max(AH, TH);
  FreeTarget;
  FillChar(ICI, SizeOf(ICI), 0);
  ICI.sType := 14;
  ICI.imageType := 1;                               { 2D }
  ICI.format := VK_FORMAT_B8G8R8A8_UNORM;
  ICI.extent.W := AW;
  ICI.extent.H := AH;
  ICI.extent.D := 1;
  ICI.mipLevels := 1;
  ICI.arrayLayers := 1;
  ICI.samples := 1;
  ICI.tiling := 0;                                  { OPTIMAL }
  ICI.usage := $10 or $1;                           { COLOR_ATTACHMENT | TRANSFER_SRC }
  ICI.sharingMode := 0;
  ICI.initialLayout := 0;
  Check(CreateImage(Dev, ICI, nil, Img), 'vkCreateImage');
  GetImageReq(Dev, Img, Req);
  MAI.sType := 5;
  MAI.pNext := nil;
  MAI.allocationSize := Req.size;
  MAI.memoryTypeIndex := MemType(Req.memoryTypeBits, 1);   { DEVICE_LOCAL }
  Check(AllocateMemory(Dev, MAI, nil, ImgMem), 'memoire image');
  Check(BindImageMemory(Dev, Img, ImgMem, 0), 'vkBindImageMemory');
  FillChar(IVC, SizeOf(IVC), 0);
  IVC.sType := 15;
  IVC.image := Img;
  IVC.viewType := 1;
  IVC.format := VK_FORMAT_B8G8R8A8_UNORM;
  IVC.aspectMask := 1;
  IVC.levelCount := 1;
  IVC.layerCount := 1;
  Check(CreateImageView(Dev, IVC, nil, ImgView), 'vkCreateImageView');
  FillChar(FBI, SizeOf(FBI), 0);
  FBI.sType := 37;
  FBI.renderPass := RenderPass;
  FBI.attachmentCount := 1;
  FBI.pAttachments := @ImgView;
  FBI.width := AW;
  FBI.height := AH;
  FBI.layers := 1;
  Check(CreateFramebuffer(Dev, FBI, nil, Frame), 'vkCreateFramebuffer');
  { tampon de relecture (visible par le CPU) }
  FillChar(BCI, SizeOf(BCI), 0);
  BCI.sType := 12;
  BCI.size := UInt64(AW) * UInt64(AH) * 4;
  BCI.usage := $2;                                  { TRANSFER_DST }
  Check(CreateBuffer(Dev, BCI, nil, RbBuf), 'tampon de relecture');
  GetBufferReq(Dev, RbBuf, Req);
  MAI.allocationSize := Req.size;
  MAI.memoryTypeIndex := MemType(Req.memoryTypeBits, 2 or 4);   { HOST_VISIBLE | HOST_COHERENT }
  Check(AllocateMemory(Dev, MAI, nil, RbMem), 'memoire de relecture');
  Check(BindBufferMemory(Dev, RbBuf, RbMem, 0), 'vkBindBufferMemory');
  Check(MapMemory(Dev, RbMem, 0, UInt64(AW) * UInt64(AH) * 4, 0, RbPtr), 'vkMapMemory');
  TW := AW;
  TH := AH;
end;

procedure TVkShared.EnsureVertexBuffer(ACount: Integer);
var
  BCI: TVkBufferCreateInfo;
  Req: TVkMemoryRequirements;
  MAI: TVkMemoryAllocateInfo;
  NewCap: Integer;
begin
  if (ACount <= VbCap) and (VbBuf <> 0) then Exit;
  DeviceWaitIdle(Dev);
  if VbPtr <> nil then UnmapMemory(Dev, VbMem);
  VbPtr := nil;
  if VbBuf <> 0 then DestroyBuffer(Dev, VbBuf, nil);
  if VbMem <> 0 then FreeMemory(Dev, VbMem, nil);
  VbBuf := 0;
  VbMem := 0;
  NewCap := Max(ACount, 4096);
  NewCap := NewCap + NewCap div 2;
  FillChar(BCI, SizeOf(BCI), 0);
  BCI.sType := 12;
  BCI.size := UInt64(NewCap) * SizeOf(TVkVertex);
  BCI.usage := $80;                                 { VERTEX_BUFFER }
  Check(CreateBuffer(Dev, BCI, nil, VbBuf), 'tampon de sommets');
  GetBufferReq(Dev, VbBuf, Req);
  MAI.sType := 5;
  MAI.pNext := nil;
  MAI.allocationSize := Req.size;
  MAI.memoryTypeIndex := MemType(Req.memoryTypeBits, 2 or 4);
  Check(AllocateMemory(Dev, MAI, nil, VbMem), 'memoire de sommets');
  Check(BindBufferMemory(Dev, VbBuf, VbMem, 0), 'vkBindBufferMemory');
  Check(MapMemory(Dev, VbMem, 0, BCI.size, 0, VbPtr), 'vkMapMemory');
  VbCap := NewCap;
end;

procedure TVkShared.Render(const AVerts: TList<TVkVertex>; AW, AH: Integer; out APixels: PByte);
var
  Clr: TVkClearValue;
  BI: TVkCommandBufferBeginInfo;
  RBI: TVkRenderPassBeginInfo;
  VP: TVkViewport;
  Sc: TVkRect2D;
  PC: array[0..1] of Single;
  Off: UInt64;
  Cpy: TVkBufferImageCopy;
  Sub: TVkSubmitInfo;
  N: Integer;
  Buffers: VkHandle;
begin
  N := AVerts.Count;
  EnsureTarget(AW, AH);
  if N > 0 then
  begin
    EnsureVertexBuffer(N);
    Move(AVerts.List[0], VbPtr^, N * SizeOf(TVkVertex));
  end;
  Check(ResetCommandBuffer(CmdBuf, 0), 'vkResetCommandBuffer');
  FillChar(BI, SizeOf(BI), 0);
  BI.sType := 42;
  BI.flags := 1;                                    { ONE_TIME_SUBMIT }
  Check(BeginCommandBuffer(CmdBuf, BI), 'vkBeginCommandBuffer');
  Clr.c[0] := 0; Clr.c[1] := 0; Clr.c[2] := 0; Clr.c[3] := 0;      { transparent }
  FillChar(RBI, SizeOf(RBI), 0);
  RBI.sType := 43;
  RBI.renderPass := RenderPass;
  RBI.framebuffer := Frame;
  RBI.renderArea.Extent.W := AW;
  RBI.renderArea.Extent.H := AH;
  RBI.clearValueCount := 1;
  RBI.pClearValues := @Clr;
  CmdBeginRenderPass(CmdBuf, RBI, 0);
  if N > 0 then
  begin
    CmdBindPipeline(CmdBuf, 0, Pipeline);
    VP.X := 0; VP.Y := 0; VP.W := AW; VP.H := AH; VP.MinD := 0; VP.MaxD := 1;
    CmdSetViewport(CmdBuf, 0, 1, VP);
    Sc.Offset.X := 0; Sc.Offset.Y := 0; Sc.Extent.W := AW; Sc.Extent.H := AH;
    CmdSetScissor(CmdBuf, 0, 1, Sc);
    PC[0] := AW;
    PC[1] := AH;
    CmdPushConstants(CmdBuf, PipeLayout, 1, 0, 8, @PC[0]);
    Buffers := VbBuf;
    Off := 0;
    CmdBindVertexBuffers(CmdBuf, 0, 1, Buffers, Off);
    CmdDraw(CmdBuf, N, 1, 0, 0);
  end;
  CmdEndRenderPass(CmdBuf);
  FillChar(Cpy, SizeOf(Cpy), 0);
  Cpy.aspectMask := 1;
  Cpy.layerCount := 1;
  Cpy.ew := AW;
  Cpy.eh := AH;
  Cpy.ed := 1;
  CmdCopyImageToBuffer(CmdBuf, Img, 6, RbBuf, 1, Cpy);
  Check(EndCommandBuffer(CmdBuf), 'vkEndCommandBuffer');
  FillChar(Sub, SizeOf(Sub), 0);
  Sub.sType := 4;
  Sub.commandBufferCount := 1;
  Sub.pCommandBuffers := @CmdBuf;
  Check(ResetFences(Dev, 1, Fence), 'vkResetFences');
  Check(QueueSubmit(Queue, 1, Sub, Fence), 'vkQueueSubmit');
  Check(WaitForFences(Dev, 1, Fence, 1, UInt64(10) * 1000 * 1000 * 1000), 'vkWaitForFences');
  APixels := RbPtr;
end;

destructor TVkShared.Destroy;
begin
  if Dev <> nil then
  begin
    FreeTarget;
    DeviceWaitIdle(Dev);
    if VbPtr <> nil then UnmapMemory(Dev, VbMem);
    if VbBuf <> 0 then DestroyBuffer(Dev, VbBuf, nil);
    if VbMem <> 0 then FreeMemory(Dev, VbMem, nil);
    if Pipeline <> 0 then DestroyPipeline(Dev, Pipeline, nil);
    if PipeLayout <> 0 then DestroyPipelineLayout(Dev, PipeLayout, nil);
    if RenderPass <> 0 then DestroyRenderPass(Dev, RenderPass, nil);
    if ShVert <> 0 then DestroyShaderModule(Dev, ShVert, nil);
    if ShFrag <> 0 then DestroyShaderModule(Dev, ShFrag, nil);
    if Fence <> 0 then DestroyFence(Dev, Fence, nil);
    if Pool <> 0 then DestroyCommandPool(Dev, Pool, nil);
    DestroyDevice(Dev, nil);
  end;
  if Inst <> nil then DestroyInstance(Inst, nil);
  if Lib <> 0 then FreeLibrary(Lib);
  inherited Destroy;
end;

{ ---- moteur ---- }

constructor TChartRendererVulkan.Create;
begin
  inherited Create;
  FVerts := TList<TVkVertex>.Create;
  FTexts := TObjectList<TVkText>.Create(True);
  FBase := TBitmap.Create;
  FBase.PixelFormat := pf24bit;
  FFrame := TBitmap.Create;
  FFrame.PixelFormat := pf24bit;
  FGeo := TBitmap.Create;
  FGeo.PixelFormat := pf32bit;
  FMeasure := TBitmap.Create;
  FMeasure.PixelFormat := pf24bit;
  FMeasure.SetSize(8, 8);
  try
    AcquireShared;
  except
    UseFallback;
  end;
end;

destructor TChartRendererVulkan.Destroy;
begin
  if not FUseFB then ReleaseShared;
  FFB.Free;
  FVerts.Free;
  FTexts.Free;
  FBase.Free;
  FFrame.Free;
  FGeo.Free;
  FMeasure.Free;
  inherited Destroy;
end;

procedure TChartRendererVulkan.UseFallback;
begin
  if not Assigned(FFB) then FFB := TChartRendererGDIPlus.Create;
  if Assigned(FBackdrop) then FFB.SetBackdrop(FBackdrop);
  FUseFB := True;
end;

function TChartRendererVulkan.EngineName: string;
begin
  if FUseFB then Result := 'GDI+ (repli depuis Vulkan)' else Result := 'Vulkan';
end;

procedure TChartRendererVulkan.SetBackdrop(ABackdrop: TBitmap);
begin
  FBackdrop := ABackdrop;
  if Assigned(FFB) then FFB.SetBackdrop(ABackdrop);
end;

procedure TChartRendererVulkan.SetCol(AC: TColor; AA: Integer);
var
  V: Cardinal;
begin
  V := ColorToRGB(AC);
  FCol.R := GetRValue(V) / 255;
  FCol.G := GetGValue(V) / 255;
  FCol.B := GetBValue(V) / 255;
  FCol.A := EnsureRange(AA, 0, 255) / 255;
end;

{ ajoute un sommet ; en mode degrade, sa couleur suit la projection sur l'axe (interpolation continue) }
procedure TChartRendererVulkan.AddVertex(AX, AY: Single);
var
  V: TVkVertex;
begin
  if FGradOn then
    SetCol(ChartBlend(FGradFrom, FGradTo,
      EnsureRange(((AX - FGradX) * FGradUX + (AY - FGradY) * FGradUY) / FGradLen, 0, 1)), FGradAlpha);
  V := FCol;
  V.X := AX * SS;
  V.Y := AY * SS;
  FVerts.Add(V);
end;

procedure TChartRendererVulkan.Tri(const AA, AB, AC: TPointF);
begin
  AddVertex(AA.X, AA.Y);
  AddVertex(AB.X, AB.Y);
  AddVertex(AC.X, AC.Y);
end;

{ ---- triangulation (memes algorithmes que le moteur OpenGL) ---- }

function Cr(const AA, AB, AC: TPointF): Double;
begin
  Result := (AB.X - AA.X) * (AC.Y - AA.Y) - (AB.Y - AA.Y) * (AC.X - AA.X);
end;

procedure TChartRendererVulkan.FillPoly(const AP: array of TPointF);
var
  N, I, Cnt, Cur, Guard, Pv, Nx, J, Q: Integer;
  Area, Sg: Double;
  Convex, Ear: Boolean;
  Idx: TArray<Integer>;
begin
  N := Length(AP);
  if N < 3 then Exit;
  Area := 0;
  for I := 0 to N - 1 do
    Area := Area + AP[I].X * AP[(I + 1) mod N].Y - AP[(I + 1) mod N].X * AP[I].Y;
  if Abs(Area) < 1E-9 then Exit;
  if Area > 0 then Sg := 1 else Sg := -1;
  Convex := True;
  for I := 0 to N - 1 do
    if Cr(AP[(I + N - 1) mod N], AP[I], AP[(I + 1) mod N]) * Sg < -1E-6 then
    begin
      Convex := False;
      Break;
    end;
  if Convex or (N > 2500) then
  begin
    for I := 1 to N - 2 do
      Tri(AP[0], AP[I], AP[I + 1]);
    Exit;
  end;
  SetLength(Idx, N);
  for I := 0 to N - 1 do
    Idx[I] := I;
  Cnt := N;
  Cur := 0;
  Guard := 0;
  while Cnt > 3 do
  begin
    Pv := Idx[(Cur + Cnt - 1) mod Cnt];
    Nx := Idx[(Cur + 1) mod Cnt];
    Ear := Cr(AP[Pv], AP[Idx[Cur]], AP[Nx]) * Sg > 1E-9;
    if Ear then
      for J := 0 to Cnt - 1 do
      begin
        Q := Idx[J];
        if (Q = Pv) or (Q = Idx[Cur]) or (Q = Nx) then Continue;
        if ((AP[Q].X = AP[Pv].X) and (AP[Q].Y = AP[Pv].Y)) or
           ((AP[Q].X = AP[Idx[Cur]].X) and (AP[Q].Y = AP[Idx[Cur]].Y)) or
           ((AP[Q].X = AP[Nx].X) and (AP[Q].Y = AP[Nx].Y)) then Continue;
        if (Cr(AP[Pv], AP[Idx[Cur]], AP[Q]) * Sg >= 0) and
           (Cr(AP[Idx[Cur]], AP[Nx], AP[Q]) * Sg >= 0) and
           (Cr(AP[Nx], AP[Pv], AP[Q]) * Sg >= 0) then
        begin
          Ear := False;
          Break;
        end;
      end;
    if Ear then
    begin
      Tri(AP[Pv], AP[Idx[Cur]], AP[Nx]);
      for J := Cur to Cnt - 2 do
        Idx[J] := Idx[J + 1];
      Dec(Cnt);
      Cur := (Cur + Cnt - 1) mod Cnt;
      Guard := 0;
    end
    else
    begin
      Cur := (Cur + 1) mod Cnt;
      Inc(Guard);
      if Guard > Cnt then
      begin
        for J := Cur to Cnt - 2 do
          Idx[J] := Idx[J + 1];
        Dec(Cnt);
        Cur := Cur mod Cnt;
        Guard := 0;
      end;
    end;
  end;
  if Cnt = 3 then
    Tri(AP[Idx[0]], AP[Idx[1]], AP[Idx[2]]);
end;

procedure TChartRendererVulkan.StrokeSolid(const AQ: TArray<TPointF>; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  N, Segs, I, V, A, B: Integer;
  H, L, Sg, Dt, Cx: Single;
  U, Nm: TArray<TPointF>;
  P1, P2, PA, PB, M: TPointF;
begin
  N := Length(AQ);
  if N < 2 then Exit;
  if AClosed then Segs := N else Segs := N - 1;
  H := AStroke.Width / 2;
  SetLength(U, Segs);
  SetLength(Nm, Segs);
  for I := 0 to Segs - 1 do
  begin
    P1 := AQ[I];
    P2 := AQ[(I + 1) mod N];
    L := Hypot(P2.X - P1.X, P2.Y - P1.Y);
    if L < 1E-6 then L := 1E-6;
    U[I] := PointF((P2.X - P1.X) / L, (P2.Y - P1.Y) / L);
    Nm[I] := PointF(-U[I].Y * H, U[I].X * H);
  end;
  SetCol(AStroke.Color, AStroke.Alpha);
  for I := 0 to Segs - 1 do
  begin
    P1 := AQ[I];
    P2 := AQ[(I + 1) mod N];
    Tri(PointF(P1.X + Nm[I].X, P1.Y + Nm[I].Y), PointF(P2.X + Nm[I].X, P2.Y + Nm[I].Y),
        PointF(P2.X - Nm[I].X, P2.Y - Nm[I].Y));
    Tri(PointF(P1.X + Nm[I].X, P1.Y + Nm[I].Y), PointF(P2.X - Nm[I].X, P2.Y - Nm[I].Y),
        PointF(P1.X - Nm[I].X, P1.Y - Nm[I].Y));
  end;
  { jointures : onglet (limite 10) ou biseau, cote exterieur du virage }
  for V := 0 to N - 1 do
  begin
    if AClosed then
    begin
      A := (V + Segs - 1) mod Segs;
      B := V mod Segs;
    end
    else
    begin
      if (V = 0) or (V = N - 1) then Continue;
      A := V - 1;
      B := V;
    end;
    Cx := U[A].X * U[B].Y - U[A].Y * U[B].X;
    Dt := U[A].X * U[B].X + U[A].Y * U[B].Y;
    if (Abs(Cx) < 1E-5) and (Dt > 0) then Continue;
    if Cx > 0 then Sg := -1 else Sg := 1;
    P1 := AQ[V];
    PA := PointF(P1.X + Sg * Nm[A].X, P1.Y + Sg * Nm[A].Y);
    PB := PointF(P1.X + Sg * Nm[B].X, P1.Y + Sg * Nm[B].Y);
    if 1 + Dt > 0.02 then
    begin
      M := PointF(P1.X + Sg * (Nm[A].X + Nm[B].X) / (1 + Dt),
                  P1.Y + Sg * (Nm[A].Y + Nm[B].Y) / (1 + Dt));
      Tri(P1, PA, M);
      Tri(P1, M, PB);
    end
    else
      Tri(P1, PA, PB);
  end;
end;

procedure TChartRendererVulkan.StrokeDashed(const AQ: TArray<TPointF>; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  Pts: TArray<TPointF>;
  I: Integer;
  Wd, DashL, GapL, Rem, Len, Used: Single;
  Active: Boolean;
  Cur: TList<TPointF>;
  A, B, M: TPointF;
begin
  Pts := Copy(AQ);
  if AClosed then
  begin
    SetLength(Pts, Length(Pts) + 1);
    Pts[High(Pts)] := Pts[0];
  end;
  Wd := Max(AStroke.Width, 1);
  if AStroke.Dash = cdDot then DashL := Wd else DashL := 3 * Wd;
  GapL := Wd;
  Active := True;
  Rem := DashL;
  Cur := TList<TPointF>.Create;
  try
    Cur.Add(Pts[0]);
    for I := 0 to High(Pts) - 1 do
    begin
      A := Pts[I];
      B := Pts[I + 1];
      Len := Hypot(B.X - A.X, B.Y - A.Y);
      Used := 0;
      while Len - Used > Rem do
      begin
        Used := Used + Rem;
        M := PointF(A.X + (B.X - A.X) * Used / Len, A.Y + (B.Y - A.Y) * Used / Len);
        if Active then
        begin
          Cur.Add(M);
          StrokeSolid(Cur.ToArray, False, AStroke);
          Cur.Clear;
          Rem := GapL;
        end
        else
        begin
          Cur.Clear;
          Cur.Add(M);
          Rem := DashL;
        end;
        Active := not Active;
      end;
      Rem := Rem - (Len - Used);
      if Active then Cur.Add(B);
    end;
    if Active and (Cur.Count > 1) then StrokeSolid(Cur.ToArray, False, AStroke);
  finally
    Cur.Free;
  end;
end;

procedure TChartRendererVulkan.StrokePath(const AP: array of TPointF; AClosed: Boolean;
  const AStroke: TChartStroke);
var
  Q: TList<TPointF>;
  I: Integer;
  Arr: TArray<TPointF>;
begin
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Q := TList<TPointF>.Create;
  try
    for I := 0 to High(AP) do
      if (Q.Count = 0) or (Hypot(AP[I].X - Q.Last.X, AP[I].Y - Q.Last.Y) > 1E-4) then
        Q.Add(AP[I]);
    if AClosed and (Q.Count > 1) and
       (Hypot(Q.First.X - Q.Last.X, Q.First.Y - Q.Last.Y) <= 1E-4) then
      Q.Delete(Q.Count - 1);
    if Q.Count < 2 then Exit;
    if Q.Count < 3 then AClosed := False;
    Arr := Q.ToArray;
  finally
    Q.Free;
  end;
  if AStroke.Dash = cdSolid then
    StrokeSolid(Arr, AClosed, AStroke)
  else
    StrokeDashed(Arr, AClosed, AStroke);
end;

{ ---- calques ---- }

procedure TChartRendererVulkan.BeginLayer(ALayer: TChartLayer; AWidth, AHeight: Integer;
  ABack: TColor);
begin
  if FUseFB then
  begin
    FFB.BeginLayer(ALayer, AWidth, AHeight, ABack);
    if ALayer = clyStatic then SetSize(AWidth, AHeight);
    Exit;
  end;
  AWidth := Max(AWidth, 1);
  AHeight := Max(AHeight, 1);
  FLayer := ALayer;
  FVerts.Clear;
  FTexts.Clear;
  if ALayer = clyStatic then
  begin
    FBack := ABack;
    FBase.SetSize(AWidth, AHeight);
    if Assigned(FBackdrop) and (FBackdrop.Width = AWidth) and (FBackdrop.Height = AHeight) then
      FBase.Canvas.Draw(0, 0, FBackdrop)
    else
    begin
      FBase.Canvas.Brush.Style := bsSolid;
      FBase.Canvas.Brush.Color := ABack;
      FBase.Canvas.FillRect(Rect(0, 0, AWidth, AHeight));
    end;
    SetSize(AWidth, AHeight);
    FTarget := FBase;
  end
  else
  begin
    FFrame.SetSize(FBase.Width, FBase.Height);
    FFrame.Canvas.Draw(0, 0, FBase);
    FTarget := FFrame;
  end;
end;

{ geometrie du calque -> Vulkan -> image reduite (BGRA premultiplie) -> AlphaBlend sur la cible }
procedure TChartRendererVulkan.Composite;
var
  W, H, X, Y, DX, DY, I, BX0, BY0, BX1, BY1, BW, BH: Integer;
  MinX, MinY, MaxX, MaxY: Single;
  L: TArray<TVkVertex>;
  Pix: PByte;
  Row: PByte;
  Dst: PCardinal;
  Sum: array[0..3] of Cardinal;
  BF: TBlendFunction;
  Src: PByte;
begin
  W := FTarget.Width;
  H := FTarget.Height;
  if FVerts.Count = 0 then Exit;
  { zone occupee par la geometrie : seule cette partie est rendue, relue et composee }
  L := FVerts.List;
  MinX := L[0].X; MaxX := MinX; MinY := L[0].Y; MaxY := MinY;
  for I := 1 to FVerts.Count - 1 do
  begin
    if L[I].X < MinX then MinX := L[I].X;
    if L[I].X > MaxX then MaxX := L[I].X;
    if L[I].Y < MinY then MinY := L[I].Y;
    if L[I].Y > MaxY then MaxY := L[I].Y;
  end;
  BX0 := Max(0, Floor(MinX / SS) - 1);
  BY0 := Max(0, Floor(MinY / SS) - 1);
  BX1 := Min(W, Ceil(MaxX / SS) + 1);
  BY1 := Min(H, Ceil(MaxY / SS) + 1);
  BW := BX1 - BX0;
  BH := BY1 - BY0;
  if (BW <= 0) or (BH <= 0) then Exit;
  for I := 0 to FVerts.Count - 1 do
  begin
    L[I].X := L[I].X - BX0 * SS;
    L[I].Y := L[I].Y - BY0 * SS;
  end;
  Shared.Render(FVerts, BW * SS, BH * SS, Pix);
  FGeo.SetSize(BW, BH);
  for Y := 0 to BH - 1 do
  begin
    Dst := PCardinal(FGeo.ScanLine[Y]);
    for X := 0 to BW - 1 do
    begin
      Sum[0] := 0; Sum[1] := 0; Sum[2] := 0; Sum[3] := 0;
      for DY := 0 to SS - 1 do
      begin
        Row := Pix + ((Y * SS + DY) * BW * SS + X * SS) * 4;
        for DX := 0 to SS - 1 do
        begin
          Src := Row + DX * 4;
          Inc(Sum[0], Src[0]);
          Inc(Sum[1], Src[1]);
          Inc(Sum[2], Src[2]);
          Inc(Sum[3], Src[3]);
        end;
      end;
      Dst^ := (Sum[0] div (SS * SS)) or ((Sum[1] div (SS * SS)) shl 8) or
              ((Sum[2] div (SS * SS)) shl 16) or ((Sum[3] div (SS * SS)) shl 24);
      Inc(Dst);
    end;
  end;
  BF.BlendOp := AC_SRC_OVER;
  BF.BlendFlags := 0;
  BF.SourceConstantAlpha := 255;
  BF.AlphaFormat := AC_SRC_ALPHA;
  Winapi.Windows.AlphaBlend(FTarget.Canvas.Handle, BX0, BY0, BW, BH, FGeo.Canvas.Handle, 0, 0, BW, BH, BF);
end;

procedure TChartRendererVulkan.DrawTexts;
var
  T: TVkText;
  LF: TLogFont;
  W, H: Integer;
  Th, C, Sn: Double;
begin
  for T in FTexts do
    with FTarget.Canvas do
    begin
      Font.Assign(T.Font);
      Font.Color := T.Color;
      Brush.Style := bsClear;
      if not T.Rotated then
        TextOut(Round(T.X), Round(T.Y), T.S)
      else
      begin
        Th := DegToRad(T.Angle);
        C := Cos(Th);
        Sn := Sin(Th);
        W := TextWidth(T.S);
        H := TextHeight(T.S);
        GetObject(Font.Handle, SizeOf(LF), @LF);
        LF.lfEscapement := Round(-T.Angle * 10);
        LF.lfOrientation := LF.lfEscapement;
        LF.lfQuality := ANTIALIASED_QUALITY;
        Font.Handle := CreateFontIndirect(LF);
        Font.Color := T.Color;
        TextOut(Round(T.X - (W / 2 * C - H / 2 * Sn)), Round(T.Y - (W / 2 * Sn + H / 2 * C)), T.S);
      end;
    end;
end;

procedure TChartRendererVulkan.EndLayer;
begin
  if FUseFB then
  begin
    FFB.EndLayer;
    Exit;
  end;
  try
    Composite;
  except
    { echec en cours de rendu : on bascule sur GDI+ pour la suite (ce calque reste sans geometrie) }
    UseFallback;
  end;
  DrawTexts;
  FVerts.Clear;
  FTexts.Clear;
  FTarget := nil;
end;

procedure TChartRendererVulkan.Present(ACanvas: TCanvas);
begin
  if FUseFB then FFB.Present(ACanvas) else ACanvas.Draw(0, 0, FFrame);
end;

procedure TChartRendererVulkan.SaveToFile(const AFileName: string);
var
  Png: TPngImage;
begin
  if FUseFB then
  begin
    FFB.SaveToFile(AFileName);
    Exit;
  end;
  if SameText(ExtractFileExt(AFileName), '.png') then
  begin
    Png := TPngImage.Create;
    try
      Png.Assign(FFrame);
      Png.SaveToFile(AFileName);
    finally
      Png.Free;
    end;
  end
  else
    FFrame.SaveToFile(AFileName);
end;

procedure TChartRendererVulkan.CopyToClipboard;
begin
  if FUseFB then FFB.CopyToClipboard else Clipboard.Assign(FFrame);
end;

function TChartRendererVulkan.TextWidth(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextWidth(AText);
end;

function TChartRendererVulkan.TextHeight(const AText: string; AFont: TFont): Integer;
begin
  FMeasure.Canvas.Font.Assign(AFont);
  Result := FMeasure.Canvas.TextHeight(AText);
end;

{ ---- primitives ---- }

procedure TChartRendererVulkan.Line(AX1, AY1, AX2, AY2: Single; const AStroke: TChartStroke);
begin
  if FUseFB then begin FFB.Line(AX1, AY1, AX2, AY2, AStroke); Exit; end;
  StrokePath([PointF(AX1, AY1), PointF(AX2, AY2)], False, AStroke);
end;

procedure TChartRendererVulkan.Polyline(const AP: array of TPointF; const AStroke: TChartStroke);
begin
  if FUseFB then begin FFB.Polyline(AP, AStroke); Exit; end;
  if Length(AP) < 2 then Exit;
  StrokePath(AP, False, AStroke);
end;

procedure TChartRendererVulkan.Polygon(const AP: array of TPointF; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if FUseFB then begin FFB.Polygon(AP, AFill, AStroke); Exit; end;
  if Length(AP) < 3 then Exit;
  if AFill.Alpha > 0 then
  begin
    SetCol(AFill.Color, AFill.Alpha);
    FillPoly(AP);
  end;
  StrokePath(AP, True, AStroke);
end;

procedure TChartRendererVulkan.Ellipse(ACX, ACY, ARX, ARY: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  A: Double;
  P: TArray<TPointF>;
begin
  if FUseFB then begin FFB.Ellipse(ACX, ACY, ARX, ARY, AFill, AStroke); Exit; end;
  if (ARX <= 0) or (ARY <= 0) then Exit;
  N := EnsureRange(Ceil(Sqrt(Max(ARX, ARY)) * 6), 24, 400);
  SetLength(P, N);
  for I := 0 to N - 1 do
  begin
    A := 2 * Pi * I / N;
    P[I] := PointF(ACX + ARX * Cos(A), ACY + ARY * Sin(A));
  end;
  if AFill.Alpha > 0 then
  begin
    SetCol(AFill.Color, AFill.Alpha);
    for I := 0 to N - 1 do
      Tri(PointF(ACX, ACY), P[I], P[(I + 1) mod N]);
  end;
  StrokePath(P, True, AStroke);
end;

{ ---- degrades natifs : couleur par sommet, interpolee par le GPU ---- }

function TChartRendererVulkan.NativeGradient: Boolean;
begin
  Result := True;
end;

procedure TChartRendererVulkan.GradientPolygon(const AP: array of TPointF; AFrom, ATo: TColor;
  AAlpha: Integer; AX1, AY1, AX2, AY2: Single);
var
  Len: Single;
begin
  if FUseFB then
  begin
    FFB.GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  if Length(AP) < 3 then Exit;
  Len := Hypot(AX2 - AX1, AY2 - AY1);
  if Len < 0.01 then
  begin
    inherited GradientPolygon(AP, AFrom, ATo, AAlpha, AX1, AY1, AX2, AY2);
    Exit;
  end;
  FGradFrom := AFrom;
  FGradTo := ATo;
  FGradAlpha := AAlpha;
  FGradX := AX1;
  FGradY := AY1;
  FGradUX := (AX2 - AX1) / Len;
  FGradUY := (AY2 - AY1) / Len;
  FGradLen := Len;
  FGradOn := True;
  try
    FillPoly(AP);
  finally
    FGradOn := False;
  end;
end;

procedure TChartRendererVulkan.GradientRect(AX, AY, AW, AH: Single; AFrom, ATo: TColor; AAlpha: Integer;
  AVertical: Boolean; const AStroke: TChartStroke);
var
  Q: array[0..3] of TPointF;
begin
  if FUseFB then
  begin
    FFB.GradientRect(AX, AY, AW, AH, AFrom, ATo, AAlpha, AVertical, AStroke);
    Exit;
  end;
  if (AW <= 0) or (AH <= 0) then Exit;
  Q[0] := PointF(AX, AY);
  Q[1] := PointF(AX + AW, AY);
  Q[2] := PointF(AX + AW, AY + AH);
  Q[3] := PointF(AX, AY + AH);
  if AVertical then
    GradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX, AY + AH)
  else
    GradientPolygon(Q, AFrom, ATo, AAlpha, AX, AY, AX + AW, AY);
  if AStroke.Width > 0 then Rectangle(AX, AY, AW, AH, NoFill, AStroke);
end;

{ disque a degrade radial : un seul eventail, centre ACenter -> bord AEdge }
procedure TChartRendererVulkan.Disc(ACX, ACY, ARadius: Single; ACenter, AEdge: TColor);
var
  N, I: Integer;
  A0, A1: Double;
  V: TVkVertex;

  procedure Push(AX, AY: Single; AColor: TColor);
  begin
    SetCol(AColor, 255);
    V := FCol;
    V.X := AX * SS;
    V.Y := AY * SS;
    FVerts.Add(V);
  end;

begin
  if FUseFB then
  begin
    FFB.Disc(ACX, ACY, ARadius, ACenter, AEdge);
    Exit;
  end;
  if ARadius <= 0 then Exit;
  N := EnsureRange(Ceil(Sqrt(ARadius) * 6), 24, 400);
  for I := 0 to N - 1 do
  begin
    A0 := 2 * Pi * I / N;
    A1 := 2 * Pi * (I + 1) / N;
    Push(ACX, ACY, ACenter);
    Push(ACX + ARadius * Cos(A0), ACY + ARadius * Sin(A0), AEdge);
    Push(ACX + ARadius * Cos(A1), ACY + ARadius * Sin(A1), AEdge);
  end;
end;

procedure TChartRendererVulkan.Rectangle(AX, AY, AW, AH: Single; const AFill: TChartFill;
  const AStroke: TChartStroke);
begin
  if FUseFB then begin FFB.Rectangle(AX, AY, AW, AH, AFill, AStroke); Exit; end;
  if AW < 0 then
  begin
    AX := AX + AW;
    AW := -AW;
  end;
  if AH < 0 then
  begin
    AY := AY + AH;
    AH := -AH;
  end;
  if AFill.Alpha > 0 then
  begin
    SetCol(AFill.Color, AFill.Alpha);
    Tri(PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH));
    Tri(PointF(AX, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH));
  end;
  StrokePath([PointF(AX, AY), PointF(AX + AW, AY), PointF(AX + AW, AY + AH), PointF(AX, AY + AH)],
    True, AStroke);
end;

procedure TChartRendererVulkan.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg: Single;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  A: Double;
  P: TArray<TPointF>;
  Full: Boolean;
begin
  if FUseFB then begin FFB.Arc(ACX, ACY, ARadius, AStartDeg, ASweepDeg, AStroke); Exit; end;
  if (ARadius < 0.5) or (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  Full := Abs(ASweepDeg) >= 360;
  if Full then ASweepDeg := 360;
  N := EnsureRange(Ceil(Abs(DegToRad(ASweepDeg)) * ARadius / 3), 4, 1440);
  if Full then SetLength(P, N) else SetLength(P, N + 1);
  for I := 0 to High(P) do
  begin
    A := DegToRad(AStartDeg + ASweepDeg * I / N);
    P[I] := PointF(ACX + ARadius * Cos(A), ACY + ARadius * Sin(A));
  end;
  StrokePath(P, Full, AStroke);
end;

procedure TChartRendererVulkan.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4: Single;
  const AStroke: TChartStroke);
var
  N, I: Integer;
  T, U: Double;
  P: TArray<TPointF>;
begin
  if FUseFB then begin FFB.Bezier(AX1, AY1, AX2, AY2, AX3, AY3, AX4, AY4, AStroke); Exit; end;
  if (AStroke.Width <= 0) or (AStroke.Alpha = 0) then Exit;
  N := EnsureRange(Ceil((Hypot(AX2 - AX1, AY2 - AY1) + Hypot(AX3 - AX2, AY3 - AY2) +
    Hypot(AX4 - AX3, AY4 - AY3)) / 4), 8, 256);
  SetLength(P, N + 1);
  for I := 0 to N do
  begin
    T := I / N;
    U := 1 - T;
    P[I] := PointF(
      U * U * U * AX1 + 3 * U * U * T * AX2 + 3 * U * T * T * AX3 + T * T * T * AX4,
      U * U * U * AY1 + 3 * U * U * T * AY2 + 3 * U * T * T * AY3 + T * T * T * AY4);
  end;
  StrokePath(P, False, AStroke);
end;

procedure TChartRendererVulkan.Text(AX, AY: Single; const AText: string; AFont: TFont; AColor: TColor);
var
  T: TVkText;
begin
  if FUseFB then begin FFB.Text(AX, AY, AText, AFont, AColor); Exit; end;
  T := TVkText.Create;
  T.X := AX;
  T.Y := AY;
  T.S := AText;
  T.Font := TFont.Create;
  T.Font.Assign(AFont);
  T.Color := AColor;
  FTexts.Add(T);
end;

procedure TChartRendererVulkan.TextRotated(ACX, ACY: Single; const AText: string; AFont: TFont;
  AColor: TColor; AAngleDeg: Single);
var
  T: TVkText;
begin
  if FUseFB then begin FFB.TextRotated(ACX, ACY, AText, AFont, AColor, AAngleDeg); Exit; end;
  if AText = '' then Exit;
  T := TVkText.Create;
  T.X := ACX;
  T.Y := ACY;
  T.S := AText;
  T.Angle := AAngleDeg;
  T.Rotated := True;
  T.Font := TFont.Create;
  T.Font.Assign(AFont);
  T.Color := AColor;
  FTexts.Add(T);
end;

initialization
  RegisterChartRenderer(rsVulkan, TChartRendererVulkan);

finalization
  FreeAndNil(Shared);

end.
