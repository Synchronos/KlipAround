function Invoke-Wslc {
    $arguments = @($args)
    & wslc @arguments
    if ($LASTEXITCODE -ne 0) {
        throw "wslc $($arguments[0]) failed with exit code $LASTEXITCODE."
    }
}
