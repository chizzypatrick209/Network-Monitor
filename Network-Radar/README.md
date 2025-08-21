# Network Performance Monitoring Smart Contract

A comprehensive smart contract built for Stacks blockchain that enables decentralized network infrastructure monitoring and alerting.

## Overview

This smart contract provides a complete solution for monitoring network nodes, tracking performance metrics, managing alerts, and maintaining health scores across distributed network infrastructure. It offers real-time monitoring capabilities with customizable thresholds and automated alerting.

## Features

### Core Functionality
- **Node Registration**: Register and manage network nodes with metadata
- **Performance Monitoring**: Track key metrics like latency, packet loss, bandwidth, CPU, memory, and uptime
- **Alert Management**: Automated alert generation based on configurable thresholds
- **Health Scoring**: Real-time health assessment for individual nodes and system-wide status
- **Historical Data**: Access to performance metrics and alert history

### Key Capabilities
- Customizable performance thresholds per node
- Automated alert generation when thresholds are exceeded
- Bulk operations for managing multiple nodes
- Statistical analysis including average calculations
- System-wide health summaries
- Alert resolution tracking

## Data Structures

### Network Nodes
```clarity
{
  name: string-ascii 128,
  ip-address: string-ascii 45,
  status: string-ascii 16,
  created-at: uint,
  last-updated: uint
}
```

### Performance Metrics
```clarity
{
  latency-ms: uint,
  packet-loss-percent: uint,
  bandwidth-mbps: uint,
  cpu-usage-percent: uint,
  memory-usage-percent: uint,
  uptime-seconds: uint
}
```

### Performance Thresholds
```clarity
{
  max-latency-ms: uint,
  max-packet-loss-percent: uint,
  min-bandwidth-mbps: uint,
  max-cpu-usage-percent: uint,
  max-memory-usage-percent: uint,
  min-uptime-seconds: uint
}
```

### Alerts
```clarity
{
  node-id: string-ascii 64,
  alert-type: string-ascii 32,
  severity: string-ascii 16,
  message: string-ascii 256,
  timestamp: uint,
  resolved: bool,
  resolved-at: optional uint
}
```

## Public Functions

### Node Management
- `register-node(node-id, name, ip-address)` - Register a new network node
- `update-node-status(node-id, status)` - Update the status of an existing node
- `remove-node(node-id)` - Remove a node from monitoring
- `bulk-update-node-status(node-list, status)` - Update status for multiple nodes

### Performance Monitoring
- `record-performance-metrics(node-id, latency-ms, packet-loss-percent, bandwidth-mbps, cpu-usage-percent, memory-usage-percent, uptime-seconds)` - Record performance data
- `set-performance-thresholds(node-id, max-latency-ms, max-packet-loss-percent, min-bandwidth-mbps, max-cpu-usage-percent, max-memory-usage-percent, min-uptime-seconds)` - Set monitoring thresholds

### Alert Management
- `resolve-alert(alert-id)` - Mark an alert as resolved

### Analytics and Reporting
- `get-node-health-score(node-id)` - Calculate health score (0-100)
- `get-active-alerts-count(node-id)` - Count unresolved alerts for a node
- `get-node-metrics-history(node-id, start-time, end-time)` - Retrieve historical metrics
- `get-system-health-summary()` - Get overall system health status
- `get-node-alert-history(node-id)` - Retrieve alert history for a node
- `calculate-average-metrics(node-id, time-range-seconds)` - Calculate average metrics over time period

## Read-Only Functions

- `get-node-info(node-id)` - Retrieve node information
- `get-latest-metrics(node-id)` - Get most recent performance metrics
- `get-metrics-at-time(node-id, timestamp)` - Get metrics at specific timestamp
- `get-node-thresholds(node-id)` - Retrieve configured thresholds
- `get-alert(alert-id)` - Get alert details
- `get-system-stats()` - Get system statistics
- `is-authorized(caller)` - Check if caller has authorization

## Alert Types

The contract supports various alert types based on threshold violations:

- `HIGH_LATENCY` - When latency exceeds maximum threshold
- `HIGH_PACKET_LOSS` - When packet loss exceeds maximum threshold
- `LOW_BANDWIDTH` - When bandwidth falls below minimum threshold
- `HIGH_CPU` - When CPU usage exceeds maximum threshold
- `HIGH_MEMORY` - When memory usage exceeds maximum threshold
- `LOW_UPTIME` - When uptime falls below minimum threshold

## Severity Levels

- `critical` - Requires immediate attention
- `warning` - Should be monitored closely

## Error Codes

- `ERR-NOT-AUTHORIZED` (100) - Caller not authorized to perform operation
- `ERR-INVALID-METRICS` (101) - Invalid metric data provided
- `ERR-NODE-NOT-FOUND` (102) - Specified node does not exist
- `ERR-INVALID-THRESHOLD` (103) - Invalid threshold values
- `ERR-ALERT-NOT-FOUND` (104) - Specified alert does not exist
- `ERR-DUPLICATE-NODE` (105) - Node already exists

## Usage Example

### Register a Node
```clarity
(contract-call? .network-monitor register-node 
  "node-001" 
  "Primary Gateway" 
  "192.168.1.1")
```

### Set Performance Thresholds
```clarity
(contract-call? .network-monitor set-performance-thresholds
  "node-001"
  u100    ;; max-latency-ms
  u5      ;; max-packet-loss-percent
  u100    ;; min-bandwidth-mbps
  u80     ;; max-cpu-usage-percent
  u90     ;; max-memory-usage-percent
  u3600)  ;; min-uptime-seconds
```

### Record Performance Metrics
```clarity
(contract-call? .network-monitor record-performance-metrics
  "node-001"
  u45     ;; latency-ms
  u2      ;; packet-loss-percent
  u150    ;; bandwidth-mbps
  u65     ;; cpu-usage-percent
  u75     ;; memory-usage-percent
  u7200)  ;; uptime-seconds
```

### Get Health Score
```clarity
(contract-call? .network-monitor get-node-health-score "node-001")
```

## Authorization

All write operations require authorization from the contract owner. The contract owner is set to the transaction sender who deployed the contract.

## Limitations

- Maximum of 50 alerts can be tracked simultaneously in system health calculations
- Historical metrics collection is limited to 10 samples per query
- Node alert history is capped at 30 alerts per node
- Bulk operations support up to 10 nodes at once

## Deployment

Deploy this contract to the Stacks blockchain using Clarinet or your preferred deployment tool. The deploying address will become the contract owner with full administrative privileges.

## Security Considerations

- Only authorized users can register nodes and record metrics
- Input validation is performed on all metric values
- Percentage values are validated to be within 0-100 range
- Node existence is verified before operations