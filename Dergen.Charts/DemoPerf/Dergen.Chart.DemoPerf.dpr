{******************************************************************************
 * Dergen.Chart.DemoPerf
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
program Dergen.Chart.DemoPerf;

{ Demo de performance : temps de rendu par moteur et par nombre de points. }

uses
  Vcl.Forms,
  Dergen.Chart.Render in '..\Sources\Dergen.Chart.Render.pas',
  Dergen.Chart.Render.GDIPlus in '..\Sources\Dergen.Chart.Render.GDIPlus.pas',
  Dergen.Chart.Render.GDIText in '..\Sources\Dergen.Chart.Render.GDIText.pas',
  Dergen.Chart.Render.GDI in '..\Sources\Dergen.Chart.Render.GDI.pas',
  Dergen.Chart.Render.Mirror in '..\Sources\Dergen.Chart.Render.Mirror.pas',
  Dergen.Chart.Render.SvgDoc in '..\Sources\Dergen.Chart.Render.SvgDoc.pas',
  Dergen.Chart.Render.OpenGL in '..\Sources\Dergen.Chart.Render.OpenGL.pas',
  Dergen.Chart.Render.Direct2D in '..\Sources\Dergen.Chart.Render.Direct2D.pas',
  Dergen.Chart.Render.Vulkan in '..\Sources\Dergen.Chart.Render.Vulkan.pas',
  Dergen.Chart.Base in '..\Sources\Dergen.Chart.Base.pas',
  Dergen.Chart.Palette in '..\Sources\Dergen.Chart.Palette.pas',
  Dergen.Chart.Animation in '..\Sources\Dergen.Chart.Animation.pas',
  Dergen.Chart.Export in '..\Sources\Dergen.Chart.Export.pas',
  Dergen.Chart.Cartesian in '..\Sources\Dergen.Chart.Cartesian.pas',
  Dergen.Chart.Stats in '..\Sources\Dergen.Chart.Stats.pas',
  Dergen.Chart.Beeswarm in '..\Sources\Dergen.Chart.Beeswarm.pas',
  Dergen.Chart.Lollipop in '..\Sources\Dergen.Chart.Lollipop.pas',
  Dergen.Chart.Candlestick in '..\Sources\Dergen.Chart.Candlestick.pas',
  Dergen.Chart.DemoPerf.Main in 'Dergen.Chart.DemoPerf.Main.pas' {PerfForm};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TPerfForm, PerfForm);
  Application.Run;
end.
