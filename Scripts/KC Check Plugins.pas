unit userscript;

var
  sl: TStringList;
  targets: TStringList;
  errs: integer;
  warns: integer;
  recs: integer;
  newRecs: integer;
  curIsEsl: boolean;

procedure CheckActorEffects(e: IInterface);
var
  effects, item, target: IInterface;
  k: integer;
  raw: string;
begin
  effects := ElementByPath(e, 'Actor Effects');
  if not Assigned(effects) then Exit;
  for k := 0 to ElementCount(effects) - 1 do begin
    item := ElementByIndex(effects, k);
    raw := GetEditValue(item);
    target := LinksTo(item);
    if (raw = '') or (Pos('00000000', raw) = 1) or (not Assigned(target)) then begin
      sl.Add(Name(e) + ' unresolved SPLO entry[' + IntToStr(k) + ']: ' + raw);
      Inc(warns);
    end;
  end;
end;

procedure CheckMasters(f: IInterface);
var
  i, mCount: integer;
  mName: string;
begin
  mCount := MasterCount(f);
  sl.Add('MASTERS|' + GetFileName(f) + '|' + IntToStr(mCount));
  for i := 0 to mCount - 1 do begin
    mName := GetFileName(MasterByIndex(f, i));
    if not Assigned(FileByName(mName)) then begin
      sl.Add('MISSING_MASTER|' + GetFileName(f) + '|' + mName);
      Inc(errs);
    end;
  end;
end;

procedure Process(e: IInterface);
var
  s: string;
  fid: cardinal;
begin
  Inc(recs);
  s := Check(e);
  if s <> '' then begin
    sl.Add(Name(e) + ' -> ' + s);
    Inc(errs);
  end;
  if IsMaster(e) then begin
    Inc(newRecs);
    if curIsEsl then begin
      fid := GetLocalFormID(e) and $FFFFFF;
      if (fid >= $800) and (fid <= $FFF) then
      else if fid <> 0 then begin
        sl.Add(Name(e) + ' FormID out of ESL range: ' + IntToHex(fid, 8));
        Inc(warns);
      end;
    end;
  end;
  if Signature(e) = 'NPC_' then
    CheckActorEffects(e);
end;

function Wanted(fn: string): boolean;
begin
  if targets.Count > 0 then begin
    Result := targets.IndexOf(fn) >= 0;
    Exit;
  end;
  Result := not ((Pos('fallout4', fn) = 1) or (Pos('dlc', fn) = 1) or (Pos('cc', fn) = 1) or (Pos('unofficial', fn) = 1) or (Pos('ppf', fn) = 1) or (Pos('prp', fn) = 1) or (Pos('3dnpc', fn) = 1));
end;

function Initialize: integer;
var
  i, j: integer;
  f, r: IInterface;
  fn, targetsPath: string;
  hdr: IInterface;
  flags: cardinal;
  isEsm: boolean;
begin
  sl := TStringList.Create;
  targets := TStringList.Create;
  targetsPath := Trim(GetEnv('LIBNASTY_XEDIT_TARGETS'));
  if targetsPath = '' then
    targetsPath := ProgramPath + 'KC_Check_Targets.txt';
  if FileExists(targetsPath) then begin
    targets.LoadFromFile(targetsPath);
    for i := 0 to targets.Count - 1 do
      targets[i] := LowerCase(Trim(targets[i]));
  end;
  errs := 0;
  warns := 0;
  recs := 0;
  curIsEsl := False;
  for i := 0 to FileCount - 1 do begin
    f := FileByIndex(i);
    fn := LowerCase(GetFileName(f));
    if (Pos('fallout4', fn) = 1) or (Pos('dlc', fn) = 1) then Continue;
    if not Wanted(fn) then Continue;
    hdr := RecordBySignature(f, 'TES4');
    flags := 0;
    if Assigned(hdr) then
      flags := GetElementNativeValues(hdr, 'Record Header\Record Flags');
    curIsEsl := (flags and $200) <> 0;
    isEsm := (flags and $1) <> 0;
    newRecs := 0;
    sl.Add('PLUGIN|' + GetFileName(f) + '|ESM|' + BoolToStr(isEsm, True) + '|ESL|' + BoolToStr(curIsEsl, True) + '|RECORDS|' + IntToStr(RecordCount(f)));
    CheckMasters(f);
    for j := 0 to RecordCount(f) - 1 do begin
      r := RecordByIndex(f, j);
      Process(r);
    end;
    if curIsEsl and (newRecs > 2048) then begin
      sl.Add('ESL_CAP_EXCEEDED|' + GetFileName(f) + '|' + IntToStr(newRecs));
      Inc(warns);
    end;
    sl.Add('NEW_RECS|' + GetFileName(f) + '|' + IntToStr(newRecs));
  end;
  Result := 0;
end;

procedure Finalize;
var
  logPath: string;
begin
  logPath := Trim(GetEnv('LIBNASTY_XEDIT_LOG'));
  if logPath = '' then
    logPath := ProgramPath + 'KC_Check_Plugins.txt';
  sl.Add('CHECKED_RECS ' + IntToStr(recs));
  sl.Add('ERRORS ' + IntToStr(errs));
  sl.Add('WARNINGS ' + IntToStr(warns));
  sl.SaveToFile(logPath);
  sl.Free;
  targets.Free;
end;

end.
