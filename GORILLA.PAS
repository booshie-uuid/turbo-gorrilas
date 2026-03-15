program Gorilla;
{ ============================================================================ }
{ TURBO GORILLAS                                                               }
{ By Matthew Lynch                                                             }
{                                                                              }
{ GORILLAS.BAS in Turbo Pascal!                                                }
{                                                                              }
{ Ported to Free Pascal / Win32                                                }
{ Creative Commons Attribution-ShareAlike 3.0 Australia (CC BY-SA 3.0 AU)      }
{                                                                              } 
{ ============================================================================ }

{$IFDEF MSWINDOWS}
{$APPTYPE GUI}
{$ENDIF}
uses
  Graph,
  {$IFDEF MSWINDOWS}
  WinCrt
  {$ELSE}
  Crt
  {$ENDIF};

{ ============================================================================ }
{ SETTINGS                                                                     }
{ ============================================================================ }

const
  
  { screen }
  ScreenW = 640;
  ScreenH = 480;

  { physics }
  Gravity : Real = 9.8;
  DT      : Real = 0.18;

  { info bar - top }
  InfoBarH = 28;

  { input bar - bottom }
  InputBarH = 28;
  InputBarY = ScreenH - InputBarH;

  { gorilla }
  GorH  = 36;
  GorHW = 16; { half }

  { sun }
  SunX = 320;
  SunY = 55;
  SunR  = 18;

  { city }
  NumBuild = 9;
  SkyCol   = Black;
  BldCols  : array[0..5] of Integer =
    (Cyan, LightRed, LightGreen, LightBlue, Magenta, LightGray);

  { explosion }
  ExpRadius = 25; { max }
  ExpCols : array[0..5] of Integer =
    (Yellow, LightRed, Red, LightGray, DarkGray, Black); 

type
  Building = record
    X, W, H : Integer;
    TopY    : Integer; 
    Color   : Integer;
  end;

{ ============================================================================ }
{ MEMORY                                                                       }
{ ============================================================================ }

var
  { game }
  Buildings : array[1..NumBuild] of Building;
  Score     : array[1..2] of Integer;
  Wind      : Real;

  { gorillas }
  GorX     : array[1..2] of Integer;
  GorY     : array[1..2] of Integer;
  GorAlive : array[1..2] of Boolean;

  { graphics }
  GraphDriver : Integer;
  GraphMode   : Integer;

  { banana }
  { save and load the pixel under the banana as it moves }
  BananaSaved    : Boolean;
  BananaSavedCol : Word;
  BananaSavedX   : Integer;
  BananaSavedY   : Integer;

{ ============================================================================ }
{  HELPERS                                                                     }
{ ============================================================================ }

function RandRange(Lo, Hi : Integer) : Integer;
begin
  RandRange := Lo + Random(Hi - Lo + 1);
end;

function DegToRad(D : Real) : Real;
begin
  DegToRad := D * Pi / 180.0;
end;

procedure IntStr(N : Integer; var S : String);
begin
  Str(N, S);
end;

{ ============================================================================ }
{  GRAPHICS SETUP                                                              }
{ ============================================================================ }

procedure SetupGraphics;
begin
  GraphDriver := VGA;
  GraphMode := VGAHi;
  InitGraph(GraphDriver, GraphMode, '');
  if GraphResult <> grOk then begin
    WriteLn('Error setting up graphics: ', GraphErrorMsg(GraphResult));
    Halt(1);
  end;
  SetBkColor(Black);
  SetViewPort(0, 0, GetMaxX, GetMaxY, ClipOff);
end;

{ ============================================================================ }
{  INFORMATION BAR - TOP                                                       }
{ ============================================================================ }

procedure DrawInfoBar;
var
  Score1Txt, Score2Txt : String;
  WindTxt              : String;
  WindNum, I           : Integer;
begin
  SetFillStyle(SolidFill, DarkGray);
  Bar(0, 0, ScreenW - 1, InfoBarH - 1);
  SetTextStyle(DefaultFont, HorizDir, 1);

  { scores }
  IntStr(Score[1], Score1Txt);
  IntStr(Score[2], Score2Txt);
  SetColor(White);
  OutTextXY(4, 8, 'Player 1: ' + Score1Txt);
  OutTextXY(ScreenW - 90, 8, 'Player 2: ' + Score2Txt);

  { title }
  SetColor(Yellow);
  OutTextXY(264, 8, 'TURBO GORILLAS');

  { wind }
  SetColor(LightCyan);
  WindNum := Round(Wind);
  if WindNum = 0 then
    OutTextXY(456, 8, 'NO WIND')
  else begin
    WindTxt := '';
    if WindNum < 0 then begin
      WindTxt := ' WIND';
      for I := 1 to -WindNum do WindTxt := '<' + WindTxt;
    end else begin
      WindTxt := 'WIND ';
      for I := 1 to WindNum do WindTxt := WindTxt + '>';
    end;
    OutTextXY(430, 8, WindTxt);
  end;
end;

{ ============================================================================ }
{  INPUT BAR - BOTTOM                                                          }
{ ============================================================================ }

procedure DrawInputBar;
begin
  SetFillStyle(SolidFill, DarkGray);
  Bar(0, InputBarY, ScreenW - 1, ScreenH - 1);
end;

procedure BarReadStr(PX : Integer; Prompt : String;
                     MaxLen : Integer; var Txt : String);
var
  Ch : Char;
  PW : Integer;
begin
  Txt  := '';
  PW := TextWidth(Prompt);
  SetColor(White);
  OutTextXY(PX, InputBarY + 8, Prompt);
  repeat
    { clear input area }
    SetFillStyle(SolidFill, DarkGray);
    Bar(PX + PW, InputBarY + 1, PX + PW + 80, InputBarY + InputBarH - 2);
    SetColor(Yellow);

    { show current input and cursor }
    OutTextXY(PX + PW + 2, InputBarY + 8, Txt + '_');
    
    { read next key }
    Ch := ReadKey;
    if Ch = #0 then
      ReadKey
    else if Ch = #8 then begin
      if Length(Txt) > 0 then Delete(Txt, Length(Txt), 1);
    end else if (Ch >= '0') and (Ch <= '9') then begin
      if Length(Txt) < MaxLen then Txt := Txt + Ch;
    end else if Ch = '.' then begin
      if Length(Txt) < MaxLen then Txt := Txt + Ch;
    end;
  until Ch = #13;
end;

procedure GetInput(PlayerNum : Integer; var Ang, Vel : Real);
var
  AngTxt, VelTxt : String;
  PlayerTxt      : String;
  Code           : Integer;
  Valid          : Boolean;
  AngNum, VelNum : Real;
begin
  IntStr(PlayerNum, PlayerTxt);
  repeat
    Valid := True;

    { angle }
    DrawInputBar;
    SetColor(LightCyan);
    OutTextXY(4, InputBarY + 8, 'Player ' + PlayerTxt + ':');
    BarReadStr(80, 'Angle (0-360): ', 6, AngTxt);

    { velocity }
    DrawInputBar;
    SetColor(White);
    OutTextXY(490, InputBarY + 8, 'Angle: ' + AngTxt);
    BarReadStr(4, 'Player ' + PlayerTxt + ': Velocity (1-200): ', 6, VelTxt);

    { check values are valid }
    Val(AngTxt, AngNum, Code);
    if (Code <> 0) or (AngNum < 0.0) or (AngNum > 360.0) then
      Valid := False
    else
      Ang := AngNum;

    if Valid then begin
      Val(VelTxt, VelNum, Code);
      if (Code <> 0) or (VelNum < 1.0) or (VelNum > 200.0) then
        Valid := False
      else
        Vel := VelNum;
    end;

    if not Valid then begin
      DrawInputBar;
      SetColor(LightRed);
      OutTextXY(4, InputBarY + 8, 'Invalid Values - Please try again!');
      Delay(1200);
    end;
  until Valid;

  { clear bar }
  DrawInputBar;
end;

{ ============================================================================ }
{ CITY                                                                         }
{ ============================================================================ }

procedure BuildCity;
var
  I, Total, Remain, W : Integer;
  RawW : array[1..NumBuild] of Integer;
begin
  { random widths }
  Total := 0;
  for I := 1 to NumBuild do begin
    RawW[I] := RandRange(42, 82);
    Total   := Total + RawW[I];
  end;

  { stretch to fill screen }
  Remain := ScreenW;
  for I := 1 to NumBuild - 1 do begin
    W := RawW[I] * ScreenW div Total;
    if W < 32 then W := 32;
    Buildings[I].W := W;
    Remain := Remain - W;
  end;
  Buildings[NumBuild].W := Remain;
  if Buildings[NumBuild].W < 32 then
    Buildings[NumBuild].W := 32;

  { x positions }
  Buildings[1].X := 0;
  for I := 2 to NumBuild do
    Buildings[I].X := Buildings[I-1].X + Buildings[I-1].W;

  { heights and colours }
  for I := 1 to NumBuild do begin
    if (I = 2) or (I = 8) then
      Buildings[I].H := RandRange(100, 300)
    else
      Buildings[I].H := RandRange(60, 280);
    Buildings[I].TopY  := InputBarY - Buildings[I].H;
    Buildings[I].Color := BldCols[Random(6)];
  end;
end;

procedure DrawBuilding(I : Integer);
var
  BX, BY, BW : Integer;
  WX, WY     : Integer;
begin
  BX := Buildings[I].X;
  BY := Buildings[I].TopY;
  BW := Buildings[I].W;

  { draw buildings }
  SetColor(Buildings[I].Color);
  SetFillStyle(SolidFill, Buildings[I].Color);
  Bar(BX, BY, BX + BW - 1, InputBarY - 1);

  { draw windows }
  SetFillStyle(SolidFill, Yellow);
  SetColor(Yellow);
  WY := BY + 8;
  while WY + 5 < InputBarY - 2 do begin
    WX := BX + 5;
    while WX + 5 < BX + BW - 2 do begin
      Bar(WX, WY, WX + 4, WY + 4);
      WX := WX + 11;
    end;
    WY := WY + 13;
  end;
end;

procedure DrawCity;
var I : Integer;
begin
  for I := 1 to NumBuild do
    DrawBuilding(I);
end;

{ ============================================================================ }
{ SUN                                                                          }
{ ============================================================================ }

procedure DrawSun(Face : Integer);
{ Face: 0 = happy, 1 = upset }
var I : Integer;
begin
  { sun }
  SetColor(Yellow);
  SetFillStyle(SolidFill, Yellow);
  FillEllipse(SunX, SunY, SunR, SunR);

  { rays }
  SetColor(Yellow);
  for I := 0 to 7 do
    Line(SunX + Round(Cos(DegToRad(I * 45)) * (SunR + 2)),
         SunY + Round(Sin(DegToRad(I * 45)) * (SunR + 2)),
         SunX + Round(Cos(DegToRad(I * 45)) * (SunR + 9)),
         SunY + Round(Sin(DegToRad(I * 45)) * (SunR + 9)));

  { eyes }
  SetColor(Black);
  SetFillStyle(SolidFill, Black);
  FillEllipse(SunX - 6, SunY - 5, 3, 3);
  FillEllipse(SunX + 6, SunY - 5, 3, 3);

  if Face = 1 then begin
    { wide eyes }
    SetColor(White);
    SetFillStyle(SolidFill, White);
    FillEllipse(SunX - 6, SunY - 5, 4, 4);
    FillEllipse(SunX + 6, SunY - 5, 4, 4);
    SetColor(Black);
    SetFillStyle(SolidFill, Black);
    FillEllipse(SunX - 6, SunY - 5, 2, 2);
    FillEllipse(SunX + 6, SunY - 5, 2, 2);
    { frown }
    SetColor(Black);
    Arc(SunX, SunY + 10, 20, 160, 8);
  end else begin
    { smile }
    SetColor(Black);
    Arc(SunX, SunY + 2, 200, 340, 8);
  end;
end;

procedure UpsetSun;
begin
  DrawSun(1);
  Delay(600);
  DrawSun(0);
end;

{ ============================================================================ }
{ GORILLAS                                                                     }
{ ============================================================================ }

procedure PlaceGorillas;
begin
  GorX[1] := Buildings[2].X + Buildings[2].W div 2;
  GorY[1] := Buildings[2].TopY - GorH;
  GorX[2] := Buildings[8].X + Buildings[8].W div 2;
  GorY[2] := Buildings[8].TopY - GorH;
end;

procedure DrawGorilla(PlayerNum, Arms : Integer);
{ Arms: 0 = normal, 1 = player1 throwing, 2 = player2 throwing, 3 = victory }
var
  CX, TY : Integer;
begin
  CX := GorX[PlayerNum];
  TY := GorY[PlayerNum];

  SetColor(DarkGray);
  SetFillStyle(SolidFill, DarkGray);

  { head }
  FillEllipse(CX, TY + 7, 8, 8);

  { body }
  Bar(CX - 9, TY + 14, CX + 9, TY + 30);

  { chest stripe }
  SetFillStyle(SolidFill, LightGray);
  Bar(CX - 4, TY + 15, CX + 4, TY + 22);

  { legs }
  SetFillStyle(SolidFill, DarkGray);
  Bar(CX - 8, TY + 28, CX - 2, TY + 36);
  Bar(CX + 2, TY + 28, CX + 8, TY + 36);

  { arms }
  case Arms of
    1: begin   
         { P1 throw: right arm up, left arm down }
         Bar(CX - 16, TY + 16, CX - 9, TY + 22);
         Bar(CX + 9,  TY + 6,  CX + 16, TY + 14);
       end;
    2: begin  
         { P2 throw: left arm up, right arm down }
         Bar(CX - 16, TY + 6,  CX - 9, TY + 14);
         Bar(CX + 9,  TY + 16, CX + 16, TY + 22);
       end;
    3: begin  
         { victory: both arms up }
         Bar(CX - 16, TY + 6, CX - 9,  TY + 14);
         Bar(CX + 9,  TY + 6, CX + 16, TY + 14);
       end;
  else   
         { idle: both arms down }
         Bar(CX - 16, TY + 16, CX - 9,  TY + 22);
         Bar(CX + 9,  TY + 16, CX + 16, TY + 22);
  end;

  { eyes }
  SetColor(White);
  SetFillStyle(SolidFill, White);
  FillEllipse(CX - 3, TY + 4, 2, 2);
  FillEllipse(CX + 3, TY + 4, 2, 2);
  SetColor(Black);
  PutPixel(CX - 3, TY + 4, Black);
  PutPixel(CX + 3, TY + 4, Black);

  { mouth }
  SetColor(Black);
  Arc(CX, TY + 10, 200, 340, 5);
end;

procedure ClearGorilla(PlayerNum : Integer);
var
  CX, TY, BI : Integer;
begin
  CX := GorX[PlayerNum];
  TY := GorY[PlayerNum];
  if PlayerNum = 1 then BI := 2 else BI := 8;

  { draw sky over the gorilla }
  SetFillStyle(SolidFill, SkyCol);
  Bar(CX - GorHW - 2, TY - 2, CX + GorHW + 2, TY + GorH + 2);

  { redraw top of gorilla's building }
  SetColor(Buildings[BI].Color);
  SetFillStyle(SolidFill, Buildings[BI].Color);
  Bar(Buildings[BI].X, Buildings[BI].TopY,
      Buildings[BI].X + Buildings[BI].W - 1,
      Buildings[BI].TopY + 3);
end;

{ ============================================================================ }
{ BANANAS                                                                      }
{ ============================================================================ }

procedure SaveBananaPixel(X, Y : Integer);
begin
  if (X >= 0) and (X < ScreenW) and (Y >= 0) and (Y < ScreenH) then begin
    BananaSavedCol := GetPixel(X, Y);
    BananaSavedX := X;
    BananaSavedY := Y;
    BananaSaved  := True;
  end else
    BananaSaved := False;
end;

procedure LoadBananaPixel;
begin
  if BananaSaved then begin
    PutPixel(BananaSavedX, BananaSavedY, BananaSavedCol);
    BananaSaved := False;
  end;
end;

procedure DrawBanana(X, Y : Integer);
begin
  if (X >= 0) and (X < ScreenW) and (Y >= 0) and (Y < ScreenH) then
    PutPixel(X, Y, Yellow);
end;

{ ============================================================================ }
{ EXPLOSION                                                                    }
{ ============================================================================ }

procedure Explode(CX, CY : Integer);
var
  I, R : Integer;
begin
  for I := 0 to 5 do begin
    R := (I + 1) * (ExpRadius div 6) + 2;
    SetColor(ExpCols[I]);
    SetFillStyle(SolidFill, ExpCols[I]);
    FillEllipse(CX, CY, R, R);
    Delay(55);
  end;
  SetColor(Black);
  SetFillStyle(SolidFill, Black);
  FillEllipse(CX, CY, ExpRadius, ExpRadius);
end;

{ ============================================================================ }
{ COLLISION DETECTION                                                          }
{ ============================================================================ }

function InBox(X, Y, X1, Y1, X2, Y2 : Integer) : Boolean;
begin
  InBox := (X >= X1) and (X <= X2) and (Y >= Y1) and (Y <= Y2);
end;

function CheckCollision(X, Y : Integer) : Integer;
{ 0 = sky, 1 = building, 2 = gorilla1, 3 = gorilla2, 4 = sun }
var
  C : Word;
begin
  CheckCollision := 0;
  if (X < 0) or (X >= ScreenW) or (Y < 0) or (Y >= ScreenH) then Exit;

  if GorAlive[1] and
     InBox(X, Y, GorX[1]-GorHW, GorY[1], GorX[1]+GorHW, GorY[1]+GorH) then
  begin CheckCollision := 2; Exit; end;

  if GorAlive[2] and
     InBox(X, Y, GorX[2]-GorHW, GorY[2], GorX[2]+GorHW, GorY[2]+GorH) then
  begin CheckCollision := 3; Exit; end;

  if InBox(X, Y, SunX-SunR, SunY-SunR, SunX+SunR, SunY+SunR) then
  begin CheckCollision := 4; Exit; end;

  C := GetPixel(X, Y);
  if C <> SkyCol then CheckCollision := 1;
end;

procedure HandleCollision(HitType, HX, HY : Integer);
var
  Loser, Winner : Integer;
  WinTxt        : String;
begin
  Explode(HX, HY);

  case HitType of
    1: begin   
         { hit a building }
         { leave the hole in building }
         { redraw everything but buildings }
         if GorAlive[1] then begin
           ClearGorilla(1);
           DrawGorilla(1, 0);
         end;
         if GorAlive[2] then begin
           ClearGorilla(2);
           DrawGorilla(2, 0);
         end;
         DrawSun(0);
         DrawInfoBar;
       end;

    2, 3: begin   
         { gorilla hit }
         { 2 = player1, 3 = player2 }
         Loser  := HitType - 1; 
         Winner := 3 - Loser;

         GorAlive[Loser]  := False;
         Score[Winner]    := Score[Winner] + 1;
         DrawInfoBar;

         { draw winner celebrating }
         ClearGorilla(Winner);
         DrawGorilla(Winner, 3);

         IntStr(Winner, WinTxt);
         SetColor(Yellow);
         SetTextStyle(DefaultFont, HorizDir, 2);
         OutTextXY(ScreenW div 2 - 76, ScreenH div 2 - 10,
                   'Player ' + WinTxt + ' wins!');
         SetTextStyle(DefaultFont, HorizDir, 1);

         Delay(2500);
       end;
  end;
end;

{ ============================================================================ }
{ THROWING                                                                     }
{ ============================================================================ }

procedure CalcThrow(PlayerNum : Integer; Ang, Vel : Real);
var
  X, Y, VX, VY : Real;
  BananaHit    : Integer;
  BX, BY       : Integer;
  Step         : Integer;
begin
  BananaSaved := False;
  Step        := 0;

  { calculate the starting X and Y speeds }
  VX := Vel * Cos(DegToRad(Ang));
  VY := Vel * Sin(DegToRad(Ang));
  { player 2 throws left }
  if PlayerNum = 2 then VX := -VX;

  { start from raised hand }
  if PlayerNum = 1 then begin
    X := GorX[1] + GorHW + 3;
    Y := GorY[1] + 7;
  end else begin
    X := GorX[2] - GorHW - 3;
    Y := GorY[2] + 7;
  end;

  BX := Round(X);
  BY := Round(Y);

  repeat
    LoadBananaPixel;

    { apply gravity and wind }
    VY := VY - Gravity * DT;
    VX := VX + Wind    * DT;
    X  := X  + VX     * DT;
    Y  := Y  - VY     * DT;
    Inc(Step);

    BX := Round(X);
    BY := Round(Y);

    { banana went off the screen }
    if (X < -40) or (X > ScreenW + 40) or (Y >= InputBarY) then
      BananaHit := -1
    else begin
      { check before drawing so we don't detect the banana }
      BananaHit := 0;
      if Step > 3 then begin
        BananaHit := CheckCollision(BX, BY);
        if BananaHit = 4 then begin
          { hit the sun - make it upset }
          UpsetSun;
          BananaHit := 0;
        end;
      end;

      { draw banana - only when there is no collision }
      if BananaHit = 0 then begin
        if (BX >= 0) and (BX < ScreenW) and (BY >= 0) and (BY < ScreenH) then begin
          SaveBananaPixel(BX, BY);
          DrawBanana(BX, BY);
        end;
        Delay(28);
      end;
    end;

  until BananaHit <> 0;

  LoadBananaPixel;

  if BananaHit > 0 then
    HandleCollision(BananaHit, BX, BY);
end;

{ ============================================================================ }
{ PLAY AGAIN?                                                                  }
{ ============================================================================ }

function AskPlayAgain : Boolean;
var
  Score1Txt, Score2Txt : String;
  Ch                   : Char;
begin
  IntStr(Score[1], Score1Txt);
  IntStr(Score[2], Score2Txt);

  SetFillStyle(SolidFill, DarkGray);
  Bar(168, 178, 472, 298);
  SetColor(LightGray);
  Rectangle(168, 178, 472, 298);

  SetColor(Yellow);
  SetTextStyle(DefaultFont, HorizDir, 2);
  OutTextXY(222, 188, 'SCORES');
  SetTextStyle(DefaultFont, HorizDir, 1);

  SetColor(White);
  OutTextXY(178, 224, 'Player 1 : ' + Score1Txt + '     Player 2 : ' + Score2Txt);
  OutTextXY(178, 252, 'Play again?  (Y / N)');

  { clear any keys that were pressed before we got here }
  while KeyPressed do ReadKey;
  repeat
    Ch := UpCase(ReadKey);
  until (Ch = 'Y') or (Ch = 'N');

  AskPlayAgain := (Ch = 'Y');
end;

{ ============================================================================ }
{ INTRO SCREEN                                                                 }
{ ============================================================================ }

procedure ShowIntro;
begin
  ClearDevice;

  SetTextStyle(DefaultFont, HorizDir, 4);
  SetColor(Yellow);
  OutTextXY(86, 130, 'TURBO GORILLAS');

  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(Cyan);
  OutTextXY(240, 180, 'BY MATTHEW LYNCH');

  SetColor(White);
  OutTextXY(112, 228, 'Enter an angle and velocity to throw your banana.');
  OutTextXY(112, 246, 'Watch out for the wind!');
  OutTextXY(112, 288, 'First gorilla hit loses the round.');

  SetColor(LightGray);
  OutTextXY(196, 340, 'Press any key to begin...');

  while KeyPressed do ReadKey;
  ReadKey;
end;

{ ============================================================================ }
{ GAME LOOP                                                                    }
{ ============================================================================ }

procedure DrawScene;
begin
  ClearDevice;
  DrawInfoBar;
  DrawCity;
  DrawSun(0);
  if GorAlive[1] then DrawGorilla(1, 0);
  if GorAlive[2] then DrawGorilla(2, 0);
  DrawInputBar;
end;

procedure DoTurn(PlayerNum : Integer);
var
  Ang, Vel : Real;
begin
  { raise gorilla's arm }
  ClearGorilla(PlayerNum);
  DrawGorilla(PlayerNum, PlayerNum);

  { get input from player }
  GetInput(PlayerNum, Ang, Vel);

  { lower gorilla's arm }
  ClearGorilla(PlayerNum);
  DrawGorilla(PlayerNum, 0);

  { throw the banana }
  CalcThrow(PlayerNum, Ang, Vel);
end;

procedure DoRound;
var
  Current : Integer;
begin
  Current := 1;
  while GorAlive[1] and GorAlive[2] do begin
    DoTurn(Current);
    if not (GorAlive[1] and GorAlive[2]) then Break;
    if Current = 1 then Current := 2
    else Current := 1;
  end;
end;

{ ============================================================================ }
{ START UP & MAIN LOOP                                                         }
{ ============================================================================ }

var
  PlayAgain : Boolean;

begin
  Randomize;
  SetupGraphics;

  Score[1] := 0;
  Score[2] := 0;

  ShowIntro;

  PlayAgain := True;
  while PlayAgain do begin
    BuildCity;
    PlaceGorillas;
    GorAlive[1] := True;
    GorAlive[2] := True;
    Wind := (Random(21) - 10) * 1.0;
    DrawScene;
    DoRound;
    PlayAgain := AskPlayAgain;
  end;

  CloseGraph;
end.
