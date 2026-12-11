# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Fish_Farming is mostly a source recipe (recipes\Fish_Farming\*.json). Built here:
#  - the fish-farm model, once the custom one is built (unity\README.md); until then the saltpeter pit;
#  - fish feed (made from any carcass at the butcher table) and the fish-feed ingredient category.
#
# Fish feed category: each fish recipe has ONE feed slot, so that "Until you have" (which counts the item named
# like the recipe) works and every feed is a choice in the order's filter. A slot accepts one category, and
# dung, vegetables and animal feed share none. The game's category flags use 31 bits; the top bit is unnamed
# and unread by the game, so it is used here as a private category and added to exactly these items.
$FishFeed = @{
    Category     = [int]::MinValue          # -2147483648, the top flag bit
    ItemId       = "phrontisteries_fish_feed"
    Template     = "animal_feed"            # look, stack size and sorting group of the new item
    Items        = @("dung", "animal_feed")  # plus every vegetable (CtgVegetable = 1) and the fish feed itself
    PerCarcass   = 10
}
function Build-Fish_Farming_BaseBuildingRepository {
    param( [Parameter(Mandatory)]$RawJson )
    $out = Build-FromSource -SourcePath (Join-Path $Global:RecipesRoot "Fish_Farming\BaseBuildingRepository.json") -RawJson $RawJson
    if (Test-ModAddressables "Fish_Farming") {
        $farm = $out.repository | Where-Object { $_.id -eq "fish_farm" }
        Set-ModelMesh -Model $farm -Mesh "phrontisteries_fish_farm" -Texture "phrontisteries_fish_farm_palette"
    }
    return $out
}

function Build-Fish_Farming_Resources {
    param( [Parameter(Mandatory)]$RawJson )
    $vegetables = @($RawJson.repository | Where-Object { ([int]$_.category -band 1) -ne 0 } | ForEach-Object { $_.id })
    $out = foreach ($id in @($FishFeed.Items) + $vegetables) {
        $r = $RawJson.repository | Where-Object { $_.id -eq $id } | Select-Object -First 1
        if (-not $r) { throw "Fish feed: '$id' not found in Resources.json" }
        # Only the category changes; every existing flag is kept
        [pscustomobject][ordered]@{ id = $r.id; category = ([int]$r.category -bor $FishFeed.Category) }
    }
    $template = $RawJson.repository | Where-Object { $_.id -eq $FishFeed.Template } | Select-Object -First 1
    if (-not $template) { throw "Fish feed template '$($FishFeed.Template)' not found in Resources.json" }
    $feed = New-DeepCopy $template
    $feed.id = $FishFeed.ItemId
    $feed.locKeys = @(New-LocKeys -NameKey "Fish feed" -InfoKey "Ground carcass, fed to farmed fish.")
    $feed.category = $FishFeed.Category          # not edible, not fodder: only a fish-farm ingredient
    foreach ($p in @("nutrition", "onUseEffects")) { $feed.PSObject.Properties.Remove($p) }
    Write-Host "($($out.Count) feeds) " -NoNewline
    return @{ repository = @($out) + @($feed) }
}

function Build-Fish_Farming_Production {
    param( [Parameter(Mandatory)]$RawJson )
    $out = Build-FromSource -SourcePath (Join-Path $Global:RecipesRoot "Fish_Farming\Production.json") -RawJson $RawJson
    # Butcher table: 1 carcass of any kind (animal, settler or enemy) -> fish feed. Built from the game's own
    # butchering recipe, so the time, skill and the mood effects of butchering a person stay the game's.
    $meat = $RawJson.repository | Where-Object { $_.id -eq "meat" } | Select-Object -First 1
    if (-not $meat) { throw "Butchering recipe 'meat' not found in Production.json" }
    $feed = New-DeepCopy $meat
    $feed.id = $FishFeed.ItemId
    $feed.iconPath = $FishFeed.Template
    $feed.locKeys = @(New-LocKeys -NameKey "Fish feed ($($FishFeed.PerCarcass) per carcass)" -InfoKey "Ground carcass, fed to farmed fish.")
    $feed.forbiddenOnStart = @()
    $product = [pscustomobject][ordered]@{ blueprintID = $FishFeed.ItemId; amount = $FishFeed.PerCarcass }
    $feed | Add-Member -NotePropertyName produced -NotePropertyValue @($product) -Force
    $feed.customProducts = @(foreach ($cp in @($meat.customProducts)) {
        $c = [ordered]@{ input = $cp.input }
        if ($cp.PSObject.Properties.Name -contains 'onStartEffector') { $c.onStartEffector = $cp.onStartEffector }
        $c.output = @($product)
        [pscustomobject]$c
    })
    $out.repository = @($out.repository) + @($feed)
    return $out
}
