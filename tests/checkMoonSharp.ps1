param(
    [Parameter(Mandatory)] [string] $SavePath,
    [Parameter(Mandatory)] [string] $InterpreterPath
)

# Compile only. MoonSharp rejects some jumps that Lua 5.2 allows at the end of a block.
$ErrorActionPreference = 'Stop'
Add-Type -LiteralPath $InterpreterPath
$save = Get-Content -LiteralPath $SavePath -Raw -Encoding utf8 | ConvertFrom-Json
$interpreter = [MoonSharp.Interpreter.Script]::new()

function Test-ObjectScript($Object) {
    if ($Object.LuaScript) {
        $owner = if ($Object.GUID) { $Object.GUID } else { 'Global' }
        try {
            $null = $interpreter.LoadString($Object.LuaScript, $null, $owner)
        } catch {
            throw "$owner - $($_.Exception.GetBaseException().Message)"
        }
        $owner
    }
    foreach ($child in $Object.ContainedObjects) {
        Test-ObjectScript $child
    }
    foreach ($state in $Object.States.PSObject.Properties) {
        Test-ObjectScript $state.Value
    }
}

$scripts = @(
    Test-ObjectScript $save
    foreach ($item in $save.ObjectStates) {
        Test-ObjectScript $item
    }
)
if ($scripts -notcontains 'c35be9') { throw 'Missing preferences panel script' }
Write-Output "MoonSharp compiled $($scripts.Count) scripts in $SavePath"
