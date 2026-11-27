object PerfForm: TPerfForm
  Left = 0
  Top = 0
  Caption = 'Dergen.Chart - performance'
  ClientHeight = 640
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object PanelTop: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 36
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object CmbChart: TComboBox
      Left = 12
      Top = 8
      Width = 110
      Height = 21
      Style = csDropDownList
      TabOrder = 0
      Items.Strings = (
        'Lollipop'
        'Candlestick'
        'Beeswarm')
    end
    object CmbCount: TComboBox
      Left = 130
      Top = 8
      Width = 90
      Height = 21
      Style = csDropDownList
      TabOrder = 1
      Items.Strings = (
        '1000'
        '10000'
        '50000'
        '100000'
        '200000')
    end
    object CmbEngine: TComboBox
      Left = 228
      Top = 8
      Width = 90
      Height = 21
      Style = csDropDownList
      TabOrder = 2
      Items.Strings = (
        'GDI+'
        'OpenGL'
        'Direct2D'
        'GDI (VCL)'
        'Vulkan')
    end
    object CmbTheme: TComboBox
      Left = 326
      Top = 8
      Width = 90
      Height = 21
      Style = csDropDownList
      TabOrder = 3
      Items.Strings = (
        'Clair'
        'Sombre'
        'Pastel'
        'Mono'
        'Daltonien')
    end
    object BtnRun: TButton
      Left = 430
      Top = 5
      Width = 110
      Height = 26
      Caption = 'Mesurer'
      TabOrder = 4
      OnClick = BtnRunClick
    end
    object BtnAll: TButton
      Left = 548
      Top = 5
      Width = 150
      Height = 26
      Caption = 'Comparer les 5 moteurs'
      TabOrder = 5
      OnClick = BtnAllClick
    end
  end
  object MemoLog: TMemo
    Left = 0
    Top = 520
    Width = 1000
    Height = 120
    Align = alBottom
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 1
  end
  object PanelChart: TPanel
    Left = 0
    Top = 36
    Width = 1000
    Height = 484
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
  end
end
