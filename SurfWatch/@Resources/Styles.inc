; =====================================================================
;  SURFWATCH - Shared meter styles
;  Every block uses these, so fonts, colors and shadows stay
;  consistent. All sizes are multiplied by #Scale#.
;
;  Type scale (proportions 30 : 15 : 10)
;    Clock  time on the Clock & Weather block
;    Title  spot name, weekday
;    Place  nearest place under the title
;    Day    day of the week (data size, bold, orange)
;    Data   numbers and directions
;    Small  units and captions
;
;  Color scheme
;    Orange  primary data and values that change
;    White   supporting data and units
;    Green / red  values past the good / poor limits in Settings.inc
; =====================================================================

[Variables]
SizeTitle=22
SizeDay=11
SizeData=11
SizeSmall=7.3
SizePlace=8.5
SizeClock=44
SizeDate=11

; Extra space after each letter in data text, in pixels before scaling.
LetterSpacing=0.5

; Units directly after a number (11s 320kJ 7mph 72F 7AM) are drawn
; small and white by the InlineSetting pair in StyleUnits.
UnitPattern=(?<=\d)(?:s|kJ|mph|km/h|m|F|C|AM|PM)

[StyleBase]
AntiAlias=1
FontFace=#FontData#
FontColor=#ColorText#
StringEffect=Shadow
FontEffectColor=0,0,0,#ShadowAlpha#
; Lets Lua-set text use character references such as [\x2191].
DynamicVariables=1

; Nearest place under the title: small, a little dimmer than the text.
[StylePlace]
FontFace=#FontData#
FontSize=(#SizePlace# * #Scale#)
FontColor=#ColorText#,190
StringAlign=Center

; Display text (spot name, clock, weekday): light weight, set by
; FontHeadWeight in Settings.inc.
[StyleTitle]
FontFace=#FontHead#
FontSize=(#SizeTitle# * #Scale#)
FontWeight=#FontHeadWeight#
StringAlign=Center

; Clock & Weather block: time, then weekday and date on one line.
[StyleClockTime]
FontFace=#FontHead#
FontSize=(#SizeClock# * #Scale#)
FontWeight=#FontHeadWeight#
StringAlign=Center

[StyleClockDate]
FontSize=(#SizeDate# * #Scale#)
FontColor=#ColorAccent#
StringAlign=Center
StringCase=Upper

[StyleDay]
FontFace=#FontHead#
FontSize=(#SizeDay# * #Scale#)
FontWeight=700
StringAlign=Center
FontColor=#ColorAccent#

[StyleTime]
FontSize=(#SizeData# * #Scale#)
FontWeight=700
StringAlign=Center

[StyleData]
FontSize=(#SizeData# * #Scale#)
StringAlign=Center

[StyleDataAccent]
FontSize=(#SizeData# * #Scale#)
FontColor=#ColorAccent#
StringAlign=Center

[StyleSmall]
FontSize=(#SizeSmall# * #Scale#)
StringAlign=Center

; Sunrise / sunset beside the moon: times orange, words white.
[StyleSun]
FontSize=(#SizeSmall# * #Scale#)
StringAlign=Left
InlineSetting=Color | #ColorAccent#
InlinePattern=\d+:\d+

[StyleStatus]
FontSize=(#SizeData# * #Scale#)
FontColor=#ColorAccent#
StringAlign=Center

; Small white units after numbers. The script sets the scaled size.
; InlineSetting3 (number color) is set by the script where needed.
[StyleUnits]
InlineSetting=Size | 7
InlinePattern=#UnitPattern#
InlineSetting2=Color | #ColorText#
InlinePattern2=#UnitPattern#
InlinePattern3=^-?[\d.]+

[StyleIcon]
PreserveAspectRatio=1
AntiAlias=1

; Icon shadow: same image, tinted black, offset down-right.
[StyleIconShadow]
PreserveAspectRatio=1
AntiAlias=1
ImageTint=0,0,0
ImageAlpha=#ShadowAlpha#
