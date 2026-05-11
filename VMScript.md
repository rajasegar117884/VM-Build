You are an expert VMware PowerCLI automation engineer. Create a fully functional PowerShell script that connects to a vCenter Server and deploys a new virtual machine with full user-driven customization.

REQUIREMENTS:

1. Script must prompt the user interactively for:
   - vCenter Server FQDN or IP
   - Username and password (secure input)
   - VM Name
   - Datacenter selection
   - Cluster selection
   - Resource Pool selection
   - VM Folder selection
   - Template or ISO selection
   - Datastore selection (list all available datastores)
   - Network selection (list all available port groups)
   - CPU count
   - Memory size (GB)
   - Disk size (GB)
   - Guest OS type
   - Power on after creation (Yes/No)

2. Script must:
   - Connect to vCenter using Connect-VIServer
   - Validate user selections
   - Display available objects (clusters, datastores, networks, resource pools, folders)
   - Clone from template OR create a blank VM depending on user choice
   - Customize NIC mapping
   - Customize disk provisioning (Thin/Thick)
   - Apply hardware settings (CPU, RAM, Disk)
   - Place VM in selected folder, datastore, network, and resource pool
   - Power on VM if selected

3. Script must include:
   - Error handling
   - Clear status messages
   - Modular functions:
       • Get-UserSelection
       • Select-Datastore
       • Select-Network
       • Select-ResourcePool
       • Create-NewVM
       • Clone-FromTemplate
   - Comments explaining each step

4. Output:
   - Provide the complete PowerShell script
   - Provide instructions on how to run it (PowerCLI requirement, execution policy, etc.)
   - Ensure compatibility with PowerCLI 13+ and vCenter 7/8

GOAL:
Produce a production-ready, customizable PowerShell automation script that allows me to deploy a new VM in vCenter with full control over datastore, network, resource pool, folder, CPU, RAM, and template selection.
