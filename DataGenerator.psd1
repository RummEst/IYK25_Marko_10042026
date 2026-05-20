@{
    RootModule        = "DataGenerator.psm1"
    ModuleVersion     = "2.0.0"
    GUID              = "60876dae-d7bf-4e74-99db-9fdf2059fe07"
    Author            = "Marten"
    CompanyName       = ""
    Copyright         = "(c) Marten. Kõik õigused kaitstud."
    Description       = "Testandmete genereerimine ja kontrollimine PowerShellis"
    PowerShellVersion = "5.1"

    FunctionsToExport = @(
        'New-Files',
        'Test-Files',
        'New-Users',
        'Test-Users'
    )

    CmdletsToExport   = @()
    VariablesToExport = "*"
    AliasesToExport   = @()
}
