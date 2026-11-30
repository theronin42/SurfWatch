; =====================================================================
;  SURFWATCH - Common block setup
;  Included first by every block. Provides the shared right-click
;  menu and lock behavior.
;
;  Each block sets Block (its name, e.g. Surf) in its own [Variables]
;  section, along with Scale=#SurfScale# and Locked=#SurfLocked#. The
;  menu writes changes to <Block>Scale / <Block>Locked in Settings.inc,
;  so Settings.inc always holds the current values.
;
;  Blocks can add their own menu items through Menu1Title / Menu1Action
;  to Menu8Title / Menu8Action (see the menu notes below).
; =====================================================================

[Rainmeter]
Update=1000
AccurateText=1
DynamicWindowSize=1
; Near-invisible background so the whole block is clickable.
BackgroundMode=2
SolidColor=0,0,0,1
Group=SurfWatch

; Size and lock. Menu text switches with the lock state (0 = unlocked,
; 1 = locked); size actions keep the current Scale while locked.
ContextTitle=[#LockTitle[#Locked]]
ContextAction=[!WriteKeyValue Variables #Block#Locked "(1 - #Locked#)" "#@#Settings.inc"][!Refresh]
ContextTitle2=[#LargerTitle[#Locked]]
ContextAction2=[!WriteKeyValue Variables #Block#Scale "(#Locked# = 1 ? #Scale# : Min(Round(#Scale# + 0.1, 1), 3))" "#@#Settings.inc"][!Refresh]
ContextTitle3=[#SmallerTitle[#Locked]]
ContextAction3=[!WriteKeyValue Variables #Block#Scale "(#Locked# = 1 ? #Scale# : Max(Round(#Scale# - 0.1, 1), 0.5))" "#@#Settings.inc"][!Refresh]
ContextTitle4=[#ResetTitle[#Locked]]
ContextAction4=[!WriteKeyValue Variables #Block#Scale "(#Locked# = 1 ? #Scale# : 1)" "#@#Settings.inc"][!Refresh]
ContextTitle5=-
ContextTitle6=Edit settings
ContextAction6=["#@#Settings.inc"]
; Block-specific items, then "Buy me a bar of surf wax" in its own section at
; the bottom. Blocks without extra items use the defaults below; blocks
; with extras set Menu1 to Menu8 themselves and end with the same two
; Support entries. Rainmeter stops at the first empty title.
ContextTitle7=#Menu1Title#
ContextAction7=#Menu1Action#
ContextTitle8=#Menu2Title#
ContextAction8=#Menu2Action#
ContextTitle9=#Menu3Title#
ContextAction9=#Menu3Action#
ContextTitle10=#Menu4Title#
ContextAction10=#Menu4Action#
ContextTitle11=#Menu5Title#
ContextAction11=#Menu5Action#
ContextTitle12=#Menu6Title#
ContextAction12=#Menu6Action#
ContextTitle13=#Menu7Title#
ContextAction13=#Menu7Action#
ContextTitle14=#Menu8Title#
ContextAction14=#Menu8Action#

[Variables]
LockTitle0=Lock this block
LockTitle1=Unlock this block

LargerTitle0=Larger
LargerTitle1=Larger (unlock first)

SmallerTitle0=Smaller
SmallerTitle1=Smaller (unlock first)

ResetTitle0=Reset size
ResetTitle1=Reset size (unlock first)

; On / Off words for menu titles.
OnOff0=Off
OnOff1=On

; Menu tail. Default: a separator and "Buy me a bar of surf wax". Blocks with
; their own items override these (see the Surf block).
SupportTitle=Buy me a bar of surf wax
; Rob's Ko-fi tip page (part of SurfWatch, not a user setting).
SupportURL=https://ko-fi.com/hiimrob
SupportAction=["#SupportURL#"]
Menu1Title=-
Menu1Action=
Menu2Title=#SupportTitle#
Menu2Action=#SupportAction#
Menu3Title=
Menu3Action=
Menu4Title=
Menu4Action=
Menu5Title=
Menu5Action=
Menu6Title=
Menu6Action=
Menu7Title=
Menu7Action=
Menu8Title=
Menu8Action=

; Not in Settings.inc on purpose. You found it; we won't tell.
SurfJosh=0

@IncludeSettings=#@#Settings.inc
@IncludeStyles=#@#Styles.inc

; ---------------------------------------------------------------------
;  Applies this block's Locked setting when it loads. Only dragging is
;  controlled; every other Rainmeter skin setting is left to the user.
; ---------------------------------------------------------------------
[MeasureLock]
Measure=Calc
Formula=#Locked#
IfCondition=MeasureLock = 1
IfTrueAction=[!Draggable 0]
IfFalseAction=[!Draggable 1]
UpdateDivider=-1
