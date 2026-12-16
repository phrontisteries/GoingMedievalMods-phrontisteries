# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Glass: one Glass Wall and one Glass Floor that let daylight through to the levels below.
# The models and textures are built without Unity by tools\art\make_glass_assets.py (recipes\Glass\AddressableAssets),
# the icons by tools\art\make_glass_icons.py (recipes\Glass\Sprites).
function Set-Glass_ModInfo { return @{ tags = @("General") } }   # description: recipes\Descriptions.json

$script:Glass = @{
    # Daylight passing through one piece: 0 = none (the default), 1 = 70%, 2 = 100%, 3 = 120%
    LightTransmission = 3
    Wall  = @{ Id = "glass_wall";  From = "limestone_wall_element"; Thermal = "limestone_wall"; Materials = [ordered]@{ limestone = 3; ash = 2 } }
    Floor = @{ Id = "glass_floor"; From = "limestone_floor";        Thermal = "stone_floor";    Materials = [ordered]@{ limestone = 1; ash = 1 } }
    # The floor takes the variations of a floor with see-through shading; its border pieces join by themselves.
    FloorLooksFrom    = "metal_grated_platform"
    FloorBorderColor  = "#8FC7E8"
    StoneTint         = "#8FC7E8"     # tint of the wall shader's stone layer, which the glass block does not show
}
$script:GlassNames = @{
    glass_wall = [ordered]@{ English = "Glass Wall"; Chinese = "玻璃墙"; French = "Mur en verre"; Spanish = "Muro de vidrio"; German = "Glaswand"; Russian = "Стеклянная стена"; Japanese = "ガラスの壁"; Portugese = "Parede de Vidro"; Korean = "유리 벽"; Polish = "Szklana ściana"; Turkish = "Cam Duvar"; Italian = "Muro di Vetro" }
    glass_floor = [ordered]@{ English = "Glass Floor"; Chinese = "玻璃地板"; French = "Sol en verre"; Spanish = "Piso de vidrio"; German = "Glasboden"; Russian = "Стеклянный пол"; Japanese = "ガラスの床"; Portugese = "Piso de Vidro"; Korean = "유리 바닥"; Polish = "Szklana podłoga"; Turkish = "Cam Zemin"; Italian = "Pavimento di Vetro" }
}
$script:GlassInfo = @{
    glass_wall = @{
        English = "A block of clear glass. Daylight passes through it and grows stronger."
        Chinese = "一块透明玻璃。阳光可以穿过它并变得更强。"
        French = "Un bloc de verre transparent. La lumière du jour le traverse et s'intensifie."
        Spanish = "Un bloque de vidrio transparente. La luz del día lo atraviesa y se intensifica."
        German = "Ein Block aus klarem Glas. Tageslicht fällt hindurch und wird stärker."
        Russian = "Блок прозрачного стекла. Дневной свет проходит сквозь него и усиливается."
        Japanese = "透明なガラスのブロック。日光を通し、さらに強めます。"
        Portugese = "Um bloco de vidro transparente. A luz do dia passa por ele e fica mais forte."
        Korean = "투명한 유리 블록입니다. 햇빛이 통과하며 더 강해집니다."
        Polish = "Blok przezroczystego szkła. Światło dzienne przechodzi przez niego i staje się silniejsze."
        Turkish = "Saydam bir cam blok. Gün ışığı içinden geçer ve güçlenir."
        Italian = "Un blocco di vetro trasparente. La luce del giorno lo attraversa e si intensifica."
    }
    glass_floor = @{
        English = "A floor of clear glass. Daylight passes through it to the level below and grows stronger."
        Chinese = "透明玻璃地板。阳光可以穿过它照到下一层，并变得更强。"
        French = "Un sol en verre transparent. La lumière du jour le traverse jusqu'au niveau inférieur et s'intensifie."
        Spanish = "Un piso de vidrio transparente. La luz del día lo atraviesa hasta el nivel inferior y se intensifica."
        German = "Ein Boden aus klarem Glas. Tageslicht fällt hindurch auf die Ebene darunter und wird stärker."
        Russian = "Пол из прозрачного стекла. Дневной свет проходит сквозь него на уровень ниже и усиливается."
        Japanese = "透明なガラスの床。日光を下の階へ通し、さらに強めます。"
        Portugese = "Um piso de vidro transparente. A luz do dia passa por ele até o nível abaixo e fica mais forte."
        Korean = "투명한 유리 바닥입니다. 햇빛이 아래층까지 통과하며 더 강해집니다."
        Polish = "Podłoga z przezroczystego szkła. Światło dzienne przechodzi przez nią na niższy poziom i staje się silniejsze."
        Turkish = "Saydam cam zemin. Gün ışığı içinden geçerek alt kata ulaşır ve güçlenir."
        Italian = "Un pavimento di vetro trasparente. La luce del giorno lo attraversa fino al livello inferiore e si intensifica."
    }
}

function Set-GlassSlot { # Sets a texture slot, or a shader parameter (number, "#colour" or @{x;y}), in the shared look (list02).
    param([Parameter(Mandatory)]$Model, [Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)]$Value)
    $hits = 0
    foreach ($slot in @($Model.variationLists[1].variations[0].slots)) {
        if ($slot.slotType -eq 'Texture' -and $slot.slot -eq $Name) { $slot.value = $Value; $hits++ }
        elseif ($slot.slotType -eq 'ShaderParam' -and $slot.shaderParam.variableName -eq $Name) {
            $key = if ($Value -is [string]) { 'colorValue' } elseif ($Value -is [System.Collections.IDictionary]) { 'vector2Value' } else { 'floatValue' }
            $slot.shaderParam.$key = $Value; $hits++
        }
    }
    if ($hits -ne 1) { throw "Glass: '$Name' found $hits times on '$($Model.id)', expected once" }
}

function New-GlassPiece { # The current vanilla piece with the glass name, cost, icon, and thermal model.
    param([Parameter(Mandatory)]$RawJson, [Parameter(Mandatory)]$Piece)
    $vanilla = $RawJson.repository | Where-Object { $_.id -eq $Piece.From }
    if (-not $vanilla) { throw "Glass: '$($Piece.From)' not found in BaseBuildingRepository.json" }
    $m = New-DeepCopy $vanilla
    $m.id = $Piece.Id
    $m.iconPath = "phrontisteries_$($Piece.Id)"
    $m.locKeys = @(foreach ($lang in $GlassNames[$Piece.Id].Keys) {
        [pscustomobject][ordered]@{ languageName = $lang; name = $GlassNames[$Piece.Id][$lang]; info = $GlassInfo[$Piece.Id][$lang] }
    })
    $m.materials = [pscustomobject][ordered]@{ keys = @($Piece.Materials.Keys); values = @($Piece.Materials.Values) }
    $m.defaultThermalModelID = $Piece.Id
    $m.occlusionCullingMode = "CanBeOccludedOnly"      # never hides what is behind it
    $m.PSObject.Properties.Remove('useShadowCasters')   # casts no solid shadow
    return $m
}

function Build-Glass_BaseBuildingRepository {
    param( [Parameter(Mandatory)]$RawJson )

    $wall = New-GlassPiece $RawJson $Glass.Wall
    # One look. The game joins only its own five walls by itself (fixed ids), so every variation is the same block
    # and neither the shapes nor the "automatic" checkbox are offered.
    $list = $wall.variationLists[0]
    $base = $list.variations[0]
    foreach ($slot in $base.slots) { if ($slot.slot -in 'baseMesh', 'baseMeshLOD0') { $slot.value = "phrontisteries_glass_wall" } }
    $list.variations = @(foreach ($name in 'default', 'end', 'line', 'corner', 'edge', 'middle') {
        $v = New-DeepCopy $base; $v.name = $name; $v
    })
    $list | Add-Member -NotePropertyName hideInUI -NotePropertyValue $true -Force
    $wall | Add-Member -NotePropertyName hideAutomaticMeshCheckbox -NotePropertyValue $true -Force
    Set-GlassSlot $wall "albedo" "phrontisteries_glass_wall_dots"
    Set-GlassSlot $wall "_TriplanarColor" $Glass.StoneTint

    $floor = New-GlassPiece $RawJson $Glass.Floor
    $grate = $RawJson.repository | Where-Object { $_.id -eq $Glass.FloorLooksFrom }
    if (-not $grate) { throw "Glass: '$($Glass.FloorLooksFrom)' not found in BaseBuildingRepository.json" }
    $floor.variationLists = @((New-DeepCopy $grate).variationLists)
    foreach ($v in $floor.variationLists[0].variations) {
        foreach ($slot in $v.slots) { if ($slot.slotType -eq 'Mesh') { $slot.value = "phrontisteries_glass_floor_$($v.name)" } }
    }
    Set-GlassSlot $floor "floorAlbedo" "phrontisteries_glass_floor_clear"
    Set-GlassSlot $floor "_FloorSheetSize" ([ordered]@{ x = 1; y = 1 })
    Set-GlassSlot $floor "_FloorSheetOffset" ([ordered]@{ x = 1; y = 1 })
    Set-GlassSlot $floor "_FloorTiling" 1
    Set-GlassSlot $floor "_FloorTilingOffset" 0.5
    Set-GlassSlot $floor "_FloorNormalScale" 0
    Set-GlassSlot $floor "_Metallic" 0
    Set-GlassSlot $floor "_Smoothness" 0.3
    Set-GlassSlot $floor "_FloorColorAdd" "#000000"
    Set-GlassSlot $floor "_FloorColorMultiply" "#FFFFFF"
    Set-GlassSlot $floor "_ElementColor" $Glass.FloorBorderColor

    return @{ repository = @($wall, $floor) }
}

function Build-Glass_ThermalModels { # Insulates like limestone, but lets daylight through.
    param( [Parameter(Mandatory)]$RawJson )
    $out = foreach ($piece in $Glass.Wall, $Glass.Floor) {
        $vanilla = $RawJson.repository | Where-Object { $_.id -eq $piece.Thermal }
        if (-not $vanilla) { throw "Glass: thermal model '$($piece.Thermal)' not found in ThermalModels.json" }
        $t = New-DeepCopy $vanilla
        $t.id = $piece.Id
        $t | Add-Member -NotePropertyName lightTransmission -NotePropertyValue $Glass.LightTransmission -Force
        $t
    }
    return @{ repository = @($out) }
}
