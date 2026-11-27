{******************************************************************************
 * Dergen.Chart.Tests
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
program Dergen.Chart.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  TestFramework,
  TextTestRunner,
  Dergen.Chart.Tests.Data in 'Dergen.Chart.Tests.Data.pas',
  Dergen.Chart.Tests.Layout in 'Dergen.Chart.Tests.Layout.pas';

begin
  with TextTestRunner.RunRegisteredTests do
    Free;
  if FindCmdLineSwitch('wait') then
    ReadLn;
end.
