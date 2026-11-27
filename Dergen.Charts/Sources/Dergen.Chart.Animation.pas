{******************************************************************************
 * Dergen.Chart.Animation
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
unit Dergen.Chart.Animation;

{ Fondu enchaine entre l'ancienne et la nouvelle image d'un diagramme (Delphi 10.2).
  Extrait de TChartBase : la classe de base ne garde qu'un objet TChartCrossFade et trois appels
  (creation, Restart quand les donnees changent, Present a la place de Renderer.Present). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.ExtCtrls, Dergen.Chart.Render;

type
  TChartCrossFade = class
  private
    FOwner: TWinControl;
    FTimer: TTimer;
    FFrame, FPrev: TBitmap;
    FActive: Boolean;
    FStart: Cardinal;
    FDuration: Integer;
    procedure Tick(ASender: TObject);
  public
    constructor Create(AOwner: TWinControl);
    destructor Destroy; override;
    { les donnees ont change : fondu depuis la derniere image affichee }
    procedure Restart;
    procedure Cancel;
    { dessine l'image courante de ARenderer sur ATarget (avec fondu si actif) }
    procedure Present(ARenderer: TChartRenderer; ATarget: TCanvas; AW, AH: Integer);
    property Duration: Integer read FDuration write FDuration;
    property Active: Boolean read FActive;
  end;

implementation

constructor TChartCrossFade.Create(AOwner: TWinControl);
begin
  inherited Create;
  FOwner := AOwner;
  FDuration := 300;
  FTimer := TTimer.Create(AOwner);
  FTimer.Enabled := False;
  FTimer.Interval := 15;
  FTimer.OnTimer := Tick;
end;

destructor TChartCrossFade.Destroy;
begin
  FTimer.Free;
  FFrame.Free;
  FPrev.Free;
  inherited Destroy;
end;

procedure TChartCrossFade.Tick(ASender: TObject);
begin
  if FActive then FOwner.Invalidate else FTimer.Enabled := False;
end;

procedure TChartCrossFade.Restart;
begin
  if FPrev = nil then Exit;          // rien a fondre au premier affichage
  FActive := True;
  FStart := GetTickCount;
  FTimer.Enabled := True;
end;

procedure TChartCrossFade.Cancel;
begin
  FActive := False;
  FTimer.Enabled := False;
end;

procedure TChartCrossFade.Present(ARenderer: TChartRenderer; ATarget: TCanvas; AW, AH: Integer);
var
  T: Double;
  BF: TBlendFunction;
begin
  AW := Max(AW, 1);
  AH := Max(AH, 1);
  if FFrame = nil then
  begin
    FFrame := TBitmap.Create;
    FFrame.PixelFormat := pf24bit;
  end;
  FFrame.SetSize(AW, AH);
  ARenderer.Present(FFrame.Canvas);
  if FActive and Assigned(FPrev) and (FPrev.Width = AW) and (FPrev.Height = AH) then
  begin
    T := (GetTickCount - FStart) / Max(FDuration, 1);
    if T < 1 then
    begin
      ATarget.Draw(0, 0, FFrame);
      BF.BlendOp := AC_SRC_OVER;
      BF.BlendFlags := 0;
      BF.SourceConstantAlpha := Round(255 * (1 - T));
      BF.AlphaFormat := 0;
      Winapi.Windows.AlphaBlend(ATarget.Handle, 0, 0, AW, AH, FPrev.Canvas.Handle, 0, 0, AW, AH, BF);
      Exit;
    end;
    FActive := False;
  end;
  ATarget.Draw(0, 0, FFrame);
  if FPrev = nil then
  begin
    FPrev := TBitmap.Create;
    FPrev.PixelFormat := pf24bit;
  end;
  FPrev.Assign(FFrame);
end;

end.
