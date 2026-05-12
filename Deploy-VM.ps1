<#
This script is build by Rajasegar Nadar for Chevron - 05/11/2026
.SYNOPSIS
    Script to deploy a new Virtual Machine in vCenter interactively.

.DESCRIPTION
    This script connects to a vCenter Server and interactively prompts the user for various VM deployment options.
    It supports creating a new blank VM or cloning from an existing template.
    It prompts for Datacenter, Cluster, Resource Pool, Folder, Datastore, Network, CPU, RAM, Disk, and Guest OS.

.NOTES
    Requires VMware.PowerCLI module.
    Compatible with PowerCLI 13+ and vCenter 7/8.
#>

# Requires -Modules VMware.PowerCLI

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

#--------------------------------------------------------
# Helper Functions
#--------------------------------------------------------

Function Get-UserSelection {
    param (
        [string]$PromptMessage,
        [array]$Options,
        [string]$DisplayProperty = "Name"
    )
    
    if (-not $Options -or $Options.Count -eq 0) {
        Write-Warning "No options available for $PromptMessage."
        return $null
    }

    if ($Options.Count -eq 1) {
        Write-Host "Auto-selecting the only available option for $PromptMessage: $($Options[0].$DisplayProperty)" -ForegroundColor Green
        return $Options[0]
    }

    Write-Host "`n--- $PromptMessage ---" -ForegroundColor Cyan
    for ($i = 0; $i -lt $Options.Count; $i++) {
        $displayName = if ($Options[$i].$DisplayProperty) { $Options[$i].$DisplayProperty } else { $Options[$i] }
        Write-Host "[$i] $displayName"
    }

    $selectedIndex = -1
    while ($selectedIndex -lt 0 -or $selectedIndex -ge $Options.Count) {
        $inputStr = Read-Host "Select an option (0-$($Options.Count - 1))"
        if ([int]::TryParse($inputStr, [ref]$selectedIndex) -and $selectedIndex -ge 0 -and $selectedIndex -lt $Options.Count) {
            return $Options[$selectedIndex]
        }
        else {
            Write-Warning "Invalid selection. Please enter a valid number."
            $selectedIndex = -1
        }
    }
}

Function Select-Datastore {
    param ([VMware.VimAutomation.ViCore.Types.V1.Inventory.Cluster]$Cluster)
    $datastores = Get-Datastore -Location $Cluster | Sort-Object Name
    return Get-UserSelection -PromptMessage "Select a Datastore" -Options @($datastores)
}

Function Select-Network {
    param ([VMware.VimAutomation.ViCore.Types.V1.Inventory.Cluster]$Cluster)
    $networks = Get-VirtualPortGroup -Location $Cluster | Sort-Object Name
    return Get-UserSelection -PromptMessage "Select a Network (Port Group)" -Options @($networks)
}

Function Select-ResourcePool {
    param ([VMware.VimAutomation.ViCore.Types.V1.Inventory.Cluster]$Cluster)
    $resourcePools = Get-ResourcePool -Location $Cluster | Sort-Object Name
    return Get-UserSelection -PromptMessage "Select a Resource Pool" -Options @($resourcePools)
}

Function Create-NewVM {
    param (
        [string]$VMName,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.Folder]$Folder,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.ResourcePool]$ResourcePool,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.Datastore]$Datastore,
        [int]$CpuCount,
        [int]$MemoryGB,
        [int]$DiskSizeGB,
        [string]$DiskStorageFormat,
        [string]$GuestOS,
        [VMware.VimAutomation.ViCore.Types.V1.Host.Networking.VirtualPortGroup]$Network
    )
    
    Write-Host "Creating new blank VM: $VMName..." -ForegroundColor Cyan
    try {
        $vm = New-VM -Name $VMName -Location $Folder -ResourcePool $ResourcePool -Datastore $Datastore `
            -NumCpu $CpuCount -MemoryGB $MemoryGB -DiskGB $DiskSizeGB -DiskStorageFormat $DiskStorageFormat `
            -GuestId $GuestOS -NetworkName $Network.Name -RunAsync:$false
        Write-Host "VM '$VMName' created successfully." -ForegroundColor Green
        return $vm
    }
    catch {
        Write-Error "Failed to create new VM '$VMName'. Error: $_"
        throw
    }
}

Function Clone-FromTemplate {
    param (
        [string]$VMName,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.Template]$Template,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.Folder]$Folder,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.ResourcePool]$ResourcePool,
        [VMware.VimAutomation.ViCore.Types.V1.Inventory.Datastore]$Datastore,
        [int]$CpuCount,
        [int]$MemoryGB,
        [string]$DiskStorageFormat,
        [VMware.VimAutomation.ViCore.Types.V1.Host.Networking.VirtualPortGroup]$Network
    )
    
    Write-Host "Cloning VM '$VMName' from template '$($Template.Name)'..." -ForegroundColor Cyan
    try {
        $vm = New-VM -Name $VMName -Template $Template -Location $Folder -ResourcePool $ResourcePool -Datastore $Datastore `
            -DiskStorageFormat $DiskStorageFormat -RunAsync:$false
        
        Write-Host "Applying hardware settings (CPU: $CpuCount, RAM: ${MemoryGB}GB, Network: $($Network.Name))...." -ForegroundColor Cyan
        
        $networkAdapter = Get-NetworkAdapter -VM $vm
        if ($networkAdapter) {
            Set-NetworkAdapter -NetworkAdapter $networkAdapter -NetworkName $Network.Name -Confirm:$false | Out-Null
        }
        else {
            New-NetworkAdapter -VM $vm -NetworkName $Network.Name -StartConnected -Type Vmxnet3 | Out-Null
        }

        Set-VM -VM $vm -NumCpu $CpuCount -MemoryGB $MemoryGB -Confirm:$false | Out-Null

        Write-Host "VM '$VMName' cloned and configured successfully." -ForegroundColor Green
        return $vm
    }
    catch {
        Write-Error "Failed to clone VM from template. Error: $_"
        throw
    }
}

#--------------------------------------------------------
# Main Script Execution
#--------------------------------------------------------

try {
    Write-Host "=== VMware VM Deployment Script ===" -ForegroundColor Yellow

    # 1. Connect to vCenter
    $vCenterFQDN = Read-Host "Enter vCenter Server FQDN or IP"
    $username = Read-Host "Enter Username"
    $password = Read-Host -AsSecureString "Enter Password"
    $creds = New-Object System.Management.Automation.PSCredential($username, $password)

    Write-Host "Connecting to vCenter: $vCenterFQDN..." -ForegroundColor Cyan
    # Ignore certificate errors for self-signed certs (common in lab environments)
    Set-PowerCLIConfiguration -InvalidCertificateAction Ignore -Confirm:$false | Out-Null
    Connect-VIServer -Server $vCenterFQDN -Credential $creds -ErrorAction Stop

    # 2. Prompt for VM Name
    $vmName = Read-Host "Enter new VM Name"

    # 3. Select Datacenter
    $datacenters = Get-Datacenter | Sort-Object Name
    $selectedDatacenter = Get-UserSelection -PromptMessage "Select a Datacenter" -Options @($datacenters)

    # 4. Select Cluster
    $clusters = Get-Cluster -Location $selectedDatacenter | Sort-Object Name
    $selectedCluster = Get-UserSelection -PromptMessage "Select a Cluster" -Options @($clusters)

    # 5. Select Resource Pool
    $selectedResourcePool = Select-ResourcePool -Cluster $selectedCluster

    # 6. Select VM Folder
    $folders = Get-Folder -Location $selectedDatacenter -Type VM | Sort-Object Name
    $selectedFolder = Get-UserSelection -PromptMessage "Select a VM Folder" -Options @($folders)

    # 7. Select Datastore
    $selectedDatastore = Select-Datastore -Cluster $selectedCluster

    # 8. Select Network
    $selectedNetwork = Select-Network -Cluster $selectedCluster

    # 9. Choose Deployment Type (Template vs Blank)
    $deployTypeOptions = @("Clone from Template", "Create Blank VM")
    $deployType = Get-UserSelection -PromptMessage "Choose Deployment Type" -Options $deployTypeOptions -DisplayProperty ""

    $selectedTemplate = $null
    $guestOS = $null

    if ($deployType -eq "Clone from Template") {
        $templates = Get-Template -Location $selectedDatacenter | Sort-Object Name
        $selectedTemplate = Get-UserSelection -PromptMessage "Select a Template" -Options @($templates)
    }
    else {
        $guestOS = Read-Host "Enter Guest OS Identifier (e.g., windows9Server64Guest, rhel8_64Guest)"
    }

    # 10. Hardware Configuration
    $cpuCount = Read-Host "Enter CPU count (e.g., 2, 4, 8)"
    $memoryGB = Read-Host "Enter Memory size in GB"
    
    $diskSizeGB = 0
    if ($deployType -eq "Create Blank VM") {
        $diskSizeGB = Read-Host "Enter Disk size in GB"
    }

    $diskFormats = @("Thin", "Thick", "EagerZeroedThick")
    $selectedDiskFormat = Get-UserSelection -PromptMessage "Select Disk Provisioning Format" -Options $diskFormats -DisplayProperty ""

    # 11. Power On selection
    $powerOnChoice = Read-Host "Power on VM after creation? (Y/N)"

    # 12. Review and Confirm
    Write-Host "`n--- Deployment Summary ---" -ForegroundColor Yellow
    Write-Host "VM Name:      $vmName"
    Write-Host "vCenter:      $vCenterFQDN"
    Write-Host "Datacenter:   $($selectedDatacenter.Name)"
    Write-Host "Cluster:      $($selectedCluster.Name)"
    Write-Host "ResourcePool: $($selectedResourcePool.Name)"
    Write-Host "Folder:       $($selectedFolder.Name)"
    Write-Host "Datastore:    $($selectedDatastore.Name)"
    Write-Host "Network:      $($selectedNetwork.Name)"
    Write-Host "Deploy Type:  $deployType"
    if ($selectedTemplate) { Write-Host "Template:     $($selectedTemplate.Name)" }
    if ($guestOS) { Write-Host "Guest OS:     $guestOS" }
    Write-Host "CPU:          $cpuCount"
    Write-Host "RAM (GB):     $memoryGB"
    if ($diskSizeGB) { Write-Host "Disk (GB):    $diskSizeGB" }
    Write-Host "Disk Format:  $selectedDiskFormat"
    Write-Host "Power On:     $powerOnChoice"

    $confirm = Read-Host "Proceed with deployment? (Y/N)"
    if ($confirm -notmatch "^[Yy]") {
        Write-Host "Deployment cancelled by user." -ForegroundColor Yellow
        exit
    }

    # 13. Execute Deployment
    $newVm = $null
    if ($deployType -eq "Clone from Template") {
        $newVm = Clone-FromTemplate -VMName $vmName `
            -Template $selectedTemplate `
            -Folder $selectedFolder `
            -ResourcePool $selectedResourcePool `
            -Datastore $selectedDatastore `
            -CpuCount ([int]$cpuCount) `
            -MemoryGB ([int]$memoryGB) `
            -DiskStorageFormat $selectedDiskFormat `
            -Network $selectedNetwork
    }
    else {
        $newVm = Create-NewVM -VMName $vmName `
            -Folder $selectedFolder `
            -ResourcePool $selectedResourcePool `
            -Datastore $selectedDatastore `
            -CpuCount ([int]$cpuCount) `
            -MemoryGB ([int]$memoryGB) `
            -DiskSizeGB ([int]$diskSizeGB) `
            -DiskStorageFormat $selectedDiskFormat `
            -GuestOS $guestOS `
            -Network $selectedNetwork
    }

    # 14. Power On VM
    if ($powerOnChoice -match "^[Yy]" -and $newVm) {
        Write-Host "Powering on VM '$vmName'..." -ForegroundColor Cyan
        Start-VM -VM $newVm -Confirm:$false | Out-Null
        Write-Host "VM powered on successfully." -ForegroundColor Green
    }

    Write-Host "`nDeployment completed successfully." -ForegroundColor Green

}
catch {
    Write-Error "An error occurred during script execution: $_"
}
finally {
    if ($global:DefaultVIServers) {
        Write-Host "Disconnecting from vCenter..." -ForegroundColor Cyan
        Disconnect-VIServer -Server * -Confirm:$false -Force | Out-Null
    }
}
