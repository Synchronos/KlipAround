function Set-KlipTestCoverageConfiguration {
    param(
        [Parameter(Mandatory)][object]$Configuration,
        [Parameter(Mandatory)][string]$ProjectRoot,
        [Parameter(Mandatory)][string]$OutputDirectory,
        [Parameter(Mandatory)][version]$PesterVersion
    )

    if ($PesterVersion -ge [version]'6.0.0') {
        $Configuration.Run.RepoRoot = $ProjectRoot
        $Configuration.Run.Parallel = $false
        $Configuration.CodeCoverage.ReportRoot = $ProjectRoot
    }
    $Configuration.CodeCoverage.Enabled = $true
    $Configuration.CodeCoverage.Path = @(
        Join-Path $ProjectRoot 'KlipAround.psm1'
        Join-Path $ProjectRoot 'Private\*.ps1'
        Join-Path $ProjectRoot 'Public\*.ps1'
    )
    $Configuration.CodeCoverage.ExcludeTests = $true
    $Configuration.CodeCoverage.UseBreakpoints = $false
    $Configuration.CodeCoverage.OutputFormat = 'JaCoCo'
    $Configuration.CodeCoverage.OutputPath = Join-Path $OutputDirectory 'coverage.xml'
}

function Export-KlipTestMissedCommands {
    param(
        [Parameter(Mandatory)][object]$Result,
        [Parameter(Mandatory)][string]$OutputDirectory
    )

    if ($null -ne $Result.CodeCoverage) {
        $Result.CodeCoverage.CommandsMissed |
            Select-Object File, Function, Line, EndLine, StartColumn, EndColumn, Command |
            Export-Csv -LiteralPath (Join-Path $OutputDirectory 'missed-commands.csv') -NoTypeInformation -Encoding UTF8
    }
}
