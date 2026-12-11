# SPDX-License-Identifier: MIT  (Copyright (c) 2026 phrontisteries; see LICENSE)
# Fish_Farming is mostly a source recipe (recipes\Fish_Farming\*.json). Built here:
#  - the fish-farm model, once the custom one is built (unity\README.md); until then the saltpeter pit;
#  - the fish-feed ingredient category.
#
# Fish feed category: each fish recipe has ONE feed slot, so that "Until you have" (which counts the item named
# like the recipe) works and every feed is a choice in the order's filter. A slot accepts one category, and
# dung, vegetables and animal feed share none. The game's category flags use 31 bits; the top bit is unnamed
# and unread by the game, so it is used here as a private category and added to exactly these items.
$FishFeed = @{
    Category = [int]::MinValue                          # -2147483648, the top flag bit
    Items    = @("dung", "animal_feed", "meat", "meat_human")   # plus every vegetable (CtgVegetable = 1)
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
    Write-Host "($($out.Count) feeds) " -NoNewline
    return @{ repository = @($out) }
}
