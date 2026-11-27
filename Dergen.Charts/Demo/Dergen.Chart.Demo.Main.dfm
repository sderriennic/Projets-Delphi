object DemoForm: TDemoForm
  Left = 0
  Top = 0
  Caption = 'Dergen.Chart - demonstration'
  ClientHeight = 700
  ClientWidth = 1320
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnShow = PagesChange
  PixelsPerInch = 96
  TextHeight = 13
  object MenuPages: TPageControl
    Left = 0
    Top = 0
    Width = 1320
    Height = 98
    ActivePage = TabView
    Align = alTop
    TabOrder = 0
    object TabView: TTabSheet
      Caption = 'Affichage'
      object LblEngine: TLabel
        Left = 112
        Top = 39
        Width = 45
        Height = 13
        Caption = 'Rendu : '
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LblStyle: TLabel
        Left = 900
        Top = 39
        Width = 52
        Height = 13
        Caption = 'Style VCL :'
      end
      object ChkLabels: TCheckBox
        Left = 12
        Top = 6
        Width = 110
        Height = 20
        Caption = 'Libell'#233's'
        Checked = True
        State = cbChecked
        TabOrder = 0
        OnClick = OptionsClick
      end
      object ChkLegend: TCheckBox
        Left = 130
        Top = 6
        Width = 110
        Height = 20
        Caption = 'L'#233'gende'
        TabOrder = 1
        OnClick = OptionsClick
      end
      object ChkVertical: TCheckBox
        Left = 250
        Top = 6
        Width = 170
        Height = 20
        Caption = 'Vertical'
        TabOrder = 2
        OnClick = OptionsClick
      end
      object CmbRender: TComboBox
        Left = 12
        Top = 36
        Width = 90
        Height = 21
        Style = csDropDownList
        DropDownCount = 5
        ItemIndex = 0
        TabOrder = 3
        Text = 'GDI+'
        OnChange = OptionsClick
        Items.Strings = (
          'GDI+'
          'OpenGL'
          'Direct2D'
          'GDI (VCL)'
          'Vulkan')
      end
      object CmbTheme: TComboBox
        Left = 330
        Top = 36
        Width = 100
        Height = 21
        Style = csDropDownList
        DropDownCount = 5
        ItemIndex = 0
        TabOrder = 4
        Text = 'Clair'
        OnChange = OptionsClick
        Items.Strings = (
          'Clair'
          'Sombre'
          'Pastel'
          'Mono'
          'Daltonien')
      end
      object ChkTransparent: TCheckBox
        Left = 600
        Top = 36
        Width = 130
        Height = 20
        Caption = 'Fond transparent'
        TabOrder = 5
        OnClick = OptionsClick
      end
      object ChkTransLabels: TCheckBox
        Left = 740
        Top = 36
        Width = 150
        Height = 20
        Caption = 'Libell'#233's transparents'
        TabOrder = 6
        OnClick = OptionsClick
      end
      object ChkAnim: TCheckBox
        Left = 660
        Top = 6
        Width = 120
        Height = 20
        Caption = 'Animation'
        TabOrder = 7
        OnClick = OptionsClick2
      end
      object ChkMulti: TCheckBox
        Left = 780
        Top = 6
        Width = 120
        Height = 20
        Caption = 'Multi-s'#233'lection'
        TabOrder = 8
        OnClick = OptionsClick2
      end
      object ChkLive: TCheckBox
        Left = 920
        Top = 6
        Width = 120
        Height = 20
        Caption = 'Temps r'#233'el'
        TabOrder = 9
        OnClick = OptionsClick2
      end
      object CmbDesc: TComboBox
        Left = 440
        Top = 6
        Width = 200
        Height = 21
        Style = csDropDownList
        DropDownCount = 3
        ItemIndex = 0
        TabOrder = 10
        Text = 'Description : aucune'
        OnChange = OptionsClick2
        Items.Strings = (
          'Description : aucune'
          'Description : dans le dessin'
          'Description : info-bulle')
      end
      object CmbPalette: TComboBox
        Left = 440
        Top = 36
        Width = 150
        Height = 21
        Style = csDropDownList
        TabOrder = 11
        OnChange = OptionsClick2
      end
      object CmbStyle: TComboBox
        Left = 970
        Top = 36
        Width = 170
        Height = 21
        Style = csDropDownList
        Sorted = True
        TabOrder = 12
        OnChange = StyleChange
      end
    end
    object TabExport: TTabSheet
      Caption = 'Export'
      object BtnExport: TButton
        Left = 12
        Top = 5
        Width = 150
        Height = 26
        Caption = 'Exporter en PNG...'
        TabOrder = 0
        OnClick = ExportClick
      end
      object BtnSvg: TButton
        Left = 172
        Top = 5
        Width = 130
        Height = 26
        Caption = 'Export SVG...'
        TabOrder = 1
        OnClick = SvgClick
      end
      object BtnCsv: TButton
        Left = 312
        Top = 5
        Width = 130
        Height = 26
        Caption = 'Donn'#233'es CSV...'
        TabOrder = 2
        OnClick = CsvClick
      end
      object BtnCapture: TButton
        Left = 452
        Top = 5
        Width = 130
        Height = 26
        Caption = 'Capturer tout...'
        TabOrder = 3
        OnClick = CaptureClick
      end
      object BtnPrint: TButton
        Left = 592
        Top = 5
        Width = 130
        Height = 26
        Caption = 'Imprimer...'
        TabOrder = 4
        OnClick = PrintClick
      end
    end
    object TabData: TTabSheet
      Caption = 'Donn'#233'es'
      DesignSize = (
        1312
        70)
      object LblSource: TLabel
        Left = 12
        Top = 10
        Width = 40
        Height = 13
        Caption = 'Source :'
      end
      object CmbSource: TComboBox
        Left = 64
        Top = 6
        Width = 330
        Height = 21
        Style = csDropDownList
        TabOrder = 0
        OnChange = SourceChange
      end
      object BtnRunSource: TButton
        Left = 404
        Top = 5
        Width = 100
        Height = 23
        Caption = 'Ex'#233'cuter'
        TabOrder = 1
        OnClick = RunSourceClick
      end
      object MemoSource: TMemo
        Left = 520
        Top = 4
        Width = 760
        Height = 60
        Anchors = [akLeft, akTop, akRight, akBottom]
        ScrollBars = ssVertical
        TabOrder = 2
      end
    end
  end
  object Pages: TPageControl
    Left = 0
    Top = 98
    Width = 1320
    Height = 529
    Align = alClient
    Images = ImgList
    MultiLine = True
    TabOrder = 1
    OnChange = PagesSwitched
  end
  object PanelUsage: TPanel
    Left = 0
    Top = 627
    Width = 1320
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    Color = clInfoBk
    ParentBackground = False
    TabOrder = 2
    StyleElements = []
    object LblUsage: TLabel
      AlignWithMargins = True
      Left = 12
      Top = 6
      Width = 1296
      Height = 42
      Margins.Left = 12
      Margins.Top = 6
      Margins.Right = 12
      Margins.Bottom = 6
      Align = alClient
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clInfoText
      Font.Height = -13
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      WordWrap = True
      StyleElements = []
      ExplicitWidth = 4
      ExplicitHeight = 16
    end
  end
  object StatusBar: TStatusBar
    Left = 0
    Top = 681
    Width = 1320
    Height = 19
    Panels = <>
    SimplePanel = True
    SimpleText = 'Survolez ou cliquez un '#233'l'#233'ment'
  end
  object LiveTimer: TTimer
    Enabled = False
    Interval = 120
    OnTimer = LiveTick
    Left = 136
    Top = 158
  end
  object ImgList: TImageList
    Height = 24
    Width = 24
    Left = 40
    Top = 150
  end
end
