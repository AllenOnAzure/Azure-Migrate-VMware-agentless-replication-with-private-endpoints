# Recommended NSG for depployment onto Azure Migrate Private Endpoints subnet
$resourceGroup = "Your-RG"
$nsgName = "AzureMigrate-PrivateLink-NSG"
$location = "westeurope"
$storageRegion = "Storage.$($location.Replace(' ', ''))"  # e.g., Storage.WestEurope
$serviceBusRegion = "ServiceBus.$($location.Replace(' ', ''))"

# Create NSG
$nsg = New-AzNetworkSecurityGroup -ResourceGroupName $resourceGroup -Location $location -Name $nsgName

# Define RECOMMENDED rules
$rules = @(
    # ============ INBOUND RULES ============
    # Azure infrastructure services that initiate connections TO your private endpoints
    @{
        Name = 'Allow-AzureLoadBalancer-Inbound'
        Direction = 'Inbound'
        Priority = 100
        Source = 'AzureLoadBalancer'
        Destination = '*'
        Ports = @('443', '9443')  # Azure Migrate control + data ports
        Protocol = 'Tcp'
        Description = 'Allow Azure Load Balancer health probes and internal routing'
    },
    @{
        Name = 'Allow-AzureSiteRecovery-Inbound'
        Direction = 'Inbound'
        Priority = 110
        Source = 'AzureSiteRecovery'  # Specific service tag for ASR/Migrate
        Destination = '*'
        Ports = @('443', '9443')
        Protocol = 'Tcp'
        Description = 'Allow Azure Site Recovery/Migrate service traffic'
    },
    
    # ============ OUTBOUND RULES ============
    # Essential outbound for Azure Migrate to function
    @{
        Name = 'Allow-DNS-Outbound'
        Direction = 'Outbound'
        Priority = 100
        Source = '*'
        Destination = 'AzureDNS'
        Ports = @('53')
        Protocol = 'Udp', 'Tcp'  # DNS uses both
        Description = 'Allow DNS resolution'
    },
    @{
        Name = 'Allow-AzureActiveDirectory-Outbound'
        Direction = 'Outbound'
        Priority = 110
        Source = '*'
        Destination = 'AzureActiveDirectory'
        Ports = @('443')
        Protocol = 'Tcp'
        Description = 'Allow Azure AD authentication'
    },
    @{
        Name = 'Allow-AzureCloud-Outbound'
        Direction = 'Outbound'
        Priority = 120
        Source = '*'
        Destination = 'AzureCloud'
        Ports = @('443')
        Protocol = 'Tcp'
        Description = 'Allow Azure control plane communication'
    },
    @{
        Name = 'Allow-Storage-Outbound'
        Direction = 'Outbound'
        Priority = 130
        Source = '*'
        Destination = $storageRegion
        Ports = @('443')
        Protocol = 'Tcp'
        Description = 'Allow access to Azure Storage for logs/metadata'
    },
    @{
        Name = 'Allow-ServiceBus-Outbound'
        Direction = 'Outbound'
        Priority = 140
        Source = '*'
        Destination = $serviceBusRegion
        Ports = @('443')
        Protocol = 'Tcp'
        Description = 'Allow Service Bus messaging'
    },
    @{
        Name = 'Allow-EventHub-Outbound'
        Direction = 'Outbound'
        Priority = 150
        Source = '*'
        Destination = 'EventHub.$location'  # If Event Hubs used
        Ports = @('443')
        Protocol = 'Tcp'
        Description = 'Allow Event Hubs for logging'
    }
    
    # NOTE: Intentionally NOT including Deny-All rules at the end
    # This allows for flexibility and avoids breaking Azure services
)

# Add each rule
foreach ($rule in $rules) {
    $sourcePortRange = '*'
    $destinationPortRanges = $rule.Ports -join ','
    
    # Handle protocol array
    $protocols = $rule.Protocol
    if ($protocols -is [array]) {
        foreach ($protocol in $protocols) {
            $securityRule = New-AzNetworkSecurityRuleConfig `
                -Name "$($rule.Name)-$protocol" `
                -Description $rule.Description `
                -Access Allow `
                -Protocol $protocol `
                -Direction $rule.Direction `
                -Priority $rule.Priority `
                -SourceAddressPrefix $rule.Source `
                -SourcePortRange $sourcePortRange `
                -DestinationAddressPrefix $rule.Destination `
                -DestinationPortRange $destinationPortRanges
            
            $nsg.SecurityRules.Add($securityRule)
        }
    } else {
        $securityRule = New-AzNetworkSecurityRuleConfig `
            -Name $rule.Name `
            -Description $rule.Description `
            -Access Allow `
            -Protocol $rule.Protocol `
            -Direction $rule.Direction `
            -Priority $rule.Priority `
            -SourceAddressPrefix $rule.Source `
            -SourcePortRange $sourcePortRange `
            -DestinationAddressPrefix $rule.Destination `
            -DestinationPortRange $destinationPortRanges
        
        $nsg.SecurityRules.Add($securityRule)
    }
}

# Apply NSG
Set-AzNetworkSecurityGroup -NetworkSecurityGroup $nsg

Write-Host "✅ Recommended NSG created successfully!" -ForegroundColor Green
Write-Host "NSG Name: $nsgName" -ForegroundColor Cyan
Write-Host "" -ForegroundColor Cyan
Write-Host "📝 IMPORTANT NOTES:" -ForegroundColor Yellow
Write-Host "1. This NSG allows necessary Azure Migrate traffic" -ForegroundColor Yellow
Write-Host "2. No Deny-All rules included (prevents breaking Azure services)" -ForegroundColor Yellow
Write-Host "3. Monitor with NSG Flow Logs before adding restrictions" -ForegroundColor Yellow
