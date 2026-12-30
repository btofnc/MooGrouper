-- MooWidgets | 哞札特 | Midnight
local addon,ns=...
assert(ns.MooWidgets==nil,"MooWidgets already loaded by "..addon)
local W={version="0.2.1",theme="Midnight",prefix=addon.."_MooWidgets_"}
ns.MooWidgets=W
W.media="Interface\\AddOns\\"..addon.."\\Libs\\MooWidgets\\Media\\"
W.labels={cancel="取消",empty="無符合項目",choose="選擇或輸入關鍵字"}
local C={
 text={.90,.94,.99}, muted={.63,.73,.84}, gold={1,.80,.48},
 blue={.46,.73,1}, green={.40,.88,.73}, danger={1,.54,.49},
 panel={.055,.098,.16,.99}, head={.085,.15,.235,1}, detail={.067,.122,.196,1},
 line={.16,.235,.32,1}, border={.23,.33,.45,1}, accent={.29,.61,.98,1},
 field={.043,.082,.14,1}, normal={.098,.173,.263,1}, hover={.14,.26,.40,1},
 active={.125,.26,.43,1}, selected={.12,.23,.37,1}, idle={.079,.13,.204,.6},
 primary={.14,.38,.72,1}, primaryHover={.21,.49,.86,1},
 warn={.50,.18,.22,1}, warnHover={.69,.25,.28,1},
}
W.colors=C
