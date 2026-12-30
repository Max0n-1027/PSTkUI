# Input form: linked variables, input validation and grid layout
# Submitting the form outputs an object, e.g. $user = .\02-Form.ps1
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI')

$root = New-Tk -Title 'Register user'
$root.Resizable($true, $false)

$form = New-TtkFrame $root -Padding 16 | Set-TkPack -Fill both -Expand -PassThru
$form.GridColumnConfigure(1, @{ weight = 1 })

$name = New-TkStringVar
$age = New-TkStringVar '20'
$department = New-TkStringVar 'Engineering'
$plan = New-TkStringVar 'standard'
$notify = New-TkBooleanVar $true
$message = New-TkStringVar

New-TtkLabel $form -Text 'Name' | Set-TkGrid 0 0 -Sticky w -PadX @(0, 12) -PadY 4
$nameEntry = New-TtkEntry $form -TextVariable $name -Width 32 | Set-TkGrid 0 1 -Sticky ew -PadY 4 -PassThru

# Only accept digits. $_ describes the edit, including the resulting value.
New-TtkLabel $form -Text 'Age' | Set-TkGrid 1 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkSpinbox $form -From 0 -To 120 -TextVariable $age -Validate key -ValidateCommand { $_.NewValue -match '^\d{0,3}$' } |
    Set-TkGrid 1 1 -Sticky ew -PadY 4

New-TtkLabel $form -Text 'Department' | Set-TkGrid 2 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkCombobox $form -TextVariable $department -Values @('Engineering', 'Sales', 'Administration', 'Human Resources') -State readonly |
    Set-TkGrid 2 1 -Sticky ew -PadY 4

New-TtkLabel $form -Text 'Plan' | Set-TkGrid 3 0 -Sticky w -PadX @(0, 12) -PadY 4
$plans = New-TtkFrame $form | Set-TkGrid 3 1 -Sticky w -PadY 4 -PassThru
foreach ($item in @('Free', 'free'), @('Standard', 'standard'), @('Pro', 'pro')) {
    New-TtkRadiobutton $plans -Text $item[0] -Value $item[1] -Variable $plan | Set-TkPack -Side left -PadX @(0, 12)
}

New-TtkCheckbutton $form -Text 'Receive notifications' -Variable $notify | Set-TkGrid 4 1 -Sticky w -PadY 4
New-TtkLabel $form -TextVariable $message -Foreground '#c42b1c' | Set-TkGrid 5 0 -ColumnSpan 2 -Sticky w

$result = @{ Submitted = $false }
$submit = {
    if (-not $name.Value.Trim()) {
        $message.Value = 'Enter a name.'
        $nameEntry.Focus()
        return
    }
    $result.Submitted = $true
    $root.Destroy()
}
$buttons = New-TtkFrame $form | Set-TkGrid 6 0 -ColumnSpan 2 -Sticky e -PadY @(12, 0) -PassThru
New-TtkButton $buttons -Text 'Register' -Default active -Command $submit | Set-TkPack -Side left -PadX 6
New-TtkButton $buttons -Text 'Cancel' -Command { $root.Destroy() } | Set-TkPack -Side left

$root.Bind('<Return>', $submit)
$root.Bind('<Escape>', { $root.Destroy() })
$nameEntry.Focus()
Start-TkMainLoop $root

# Variables stay readable after the window is closed.
if ($result.Submitted) {
    [pscustomobject]@{
        Name       = $name.Value
        Age        = [int]$age.Value
        Department = $department.Value
        Plan       = $plan.Value
        Notify     = $notify.Value
    }
}
