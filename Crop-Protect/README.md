# WeatherShield: Decentralized Parametric Crop Insurance Protocol

## Overview

WeatherShield is a blockchain-based agricultural insurance platform that automates crop protection payments through weather-indexed parametric triggers. By leveraging oracle-verified meteorological data, the protocol eliminates traditional insurance claim delays and provides instant compensation to farmers when environmental conditions breach predefined thresholds.

The system supports multiple crop types with customizable risk parameters and enables transparent, trustless insurance coverage for agricultural producers worldwide.

## Key Features

- **Automated Payouts**: Insurance claims are processed automatically when weather conditions breach predefined thresholds
- **Oracle-Verified Data**: Weather data is submitted by authorized oracles to ensure accuracy and reliability
- **Multi-Crop Support**: Configurable risk parameters for different crop varieties
- **Transparent Operations**: All transactions and weather data are recorded on-chain
- **Prorated Refunds**: Farmers can cancel policies early and receive proportional refunds
- **Administrative Controls**: Protocol governance for managing oracles, fees, and system parameters

## Smart Contract Architecture

### Data Structures

#### Insurance Policies
Each farmer can hold one active policy containing:
- Premium amount paid
- Maximum coverage amount
- Insured crop variety
- Total hectares insured
- Coverage start and end blocks
- Policy status and payout status

#### Weather Records
Weather observations indexed by block height:
- Total rainfall in millimeters
- Average temperature (scaled by 10)
- Maximum wind speed in km/h
- Reporting oracle address
- Observation timestamp

#### Crop Thresholds
Environmental triggers for each crop type:
- Drought threshold (minimum rainfall)
- Flood threshold (maximum rainfall)
- Frost threshold (minimum temperature)
- Heat stress threshold (maximum temperature)
- Wind damage threshold (maximum wind speed)

## Core Functions

### For Farmers

#### create-insurance-policy
Purchase new parametric insurance coverage.

Parameters:
- `premium-payment`: Amount paid for coverage (must meet minimum requirement)
- `coverage-limit`: Maximum payout amount
- `crop-type`: Crop variety identifier (must have configured thresholds)
- `insured-area`: Number of hectares covered
- `coverage-duration`: Policy duration in blocks

Validations:
- Protocol must be operational
- Farmer cannot have existing active policy
- Premium must meet minimum threshold
- Coverage must exceed premium
- Crop type must be supported

#### execute-insurance-claim
Process insurance claim when weather conditions trigger payout.

Parameters:
- `triggering-weather-block`: Block height where adverse weather was recorded

Process:
1. Validates policy exists and is active
2. Confirms weather event occurred during coverage period
3. Evaluates if weather conditions breached thresholds
4. Collects processing fee
5. Transfers coverage amount to farmer
6. Marks policy as settled

#### terminate-policy-early
Cancel active policy and receive prorated refund.

Process:
1. Calculates remaining coverage period
2. Computes proportional refund based on unused coverage
3. Transfers refund to farmer
4. Marks policy as inactive

### For Weather Oracles

#### record-weather-observation
Submit verified weather data to the blockchain.

Parameters:
- `observation-block`: Block height for the observation
- `rainfall-amount`: Total rainfall in millimeters
- `temperature-reading`: Average temperature (scaled by 10, e.g., 250 = 25.0°C)
- `wind-speed-measurement`: Maximum wind speed in km/h
- `measurement-timestamp`: Unix timestamp of observation

Validations:
- Oracle must be authorized
- No duplicate data for the same block
- Temperature between -50°C and 100°C
- Non-negative rainfall and wind speed values

### For Administrators

#### register-weather-oracle
Grant authorization to a new weather data provider.

Parameters:
- `new-oracle-address`: Principal address to authorize

#### deauthorize-weather-oracle
Revoke oracle authorization.

Parameters:
- `oracle-to-remove`: Principal address to deauthorize

#### configure-crop-thresholds
Set environmental risk thresholds for crop varieties.

Parameters:
- `crop-identifier`: Crop variety name (max 20 characters)
- `minimum-rainfall`: Drought threshold in millimeters
- `maximum-rainfall`: Flood threshold in millimeters
- `minimum-temperature`: Frost threshold (scaled by 10)
- `maximum-temperature`: Heat stress threshold (scaled by 10)
- `maximum-wind`: Wind damage threshold in km/h

#### update-minimum-premium-requirement
Adjust the minimum premium for new policies.

Parameters:
- `new-minimum-amount`: New minimum premium in micro-STX

#### update-claim-processing-fee
Change the fee charged when processing claims.

Parameters:
- `new-fee-amount`: New processing fee in micro-STX

#### modify-protocol-operational-status
Enable or disable protocol operations.

Parameters:
- `new-operational-status`: Boolean status (true = operational, false = suspended)

#### transfer-administrative-control
Transfer protocol ownership to a new administrator.

Parameters:
- `successor-admin`: Principal address of new administrator

#### execute-emergency-fund-withdrawal
Withdraw funds from the contract in emergency situations.

Parameters:
- `withdrawal-amount`: Amount to withdraw in micro-STX

## Read-Only Functions

### get-protocol-administrator
Returns the current administrator address.

### get-farmer-policy-details
Retrieves complete policy information for a specific farmer.

Parameters:
- `farmer-address`: Principal address of the farmer

### get-weather-observation-at-block
Fetches weather data recorded at a specific block height.

Parameters:
- `block-number`: Block height to query

### is-weather-oracle-authorized
Checks if an address has oracle authorization.

Parameters:
- `oracle-address`: Principal address to check

### get-crop-threshold-configuration
Retrieves environmental thresholds for a crop variety.

Parameters:
- `crop-variety`: Crop identifier string

### is-protocol-operational
Returns the current operational status of the protocol.

### get-complete-protocol-configuration
Returns all protocol configuration parameters.

### evaluate-payout-eligibility
Determines if a claim meets eligibility requirements.

Parameters:
- `farmer-address`: Principal address of the farmer
- `weather-block-height`: Block height of weather event

Returns:
Boolean indicating if payout conditions are met.

### compute-policy-cancellation-refund
Calculates prorated refund for early policy termination.

Parameters:
- `farmer-address`: Principal address of the farmer
- `current-block-height`: Current block height

Returns:
Refund amount in micro-STX.

## Error Codes

- `u100`: ERR-UNAUTHORIZED-ACCESS - Caller lacks required permissions
- `u101`: ERR-DUPLICATE-POLICY - Farmer already has active policy
- `u102`: ERR-POLICY-NOT-FOUND - No policy exists for farmer
- `u103`: ERR-COVERAGE-PERIOD-ENDED - Weather event outside coverage period
- `u104`: ERR-INACTIVE-POLICY - Policy is not currently active
- `u105`: ERR-PAYOUT-ALREADY-EXECUTED - Claim already settled
- `u106`: ERR-PREMIUM-BELOW-MINIMUM - Premium less than required minimum
- `u107`: ERR-PROTOCOL-SUSPENDED - Protocol operations are suspended
- `u108`: ERR-INVALID-INPUT-DATA - Invalid parameter values
- `u109`: ERR-ORACLE-NOT-AUTHORIZED - Oracle lacks authorization
- `u110`: ERR-WEATHER-DATA-EXISTS - Duplicate weather data for block
- `u111`: ERR-WEATHER-DATA-MISSING - No weather data for specified block
- `u112`: ERR-CROP-CONFIGURATION-MISSING - Crop thresholds not configured
- `u113`: ERR-ORACLE-ALREADY-REGISTERED - Oracle already authorized
- `u114`: ERR-UNSUPPORTED-CROP-TYPE - Crop type not configured
- `u115`: ERR-THRESHOLD-CONFIGURATION-INVALID - Invalid threshold values

## Usage Example

### Setting Up a New Crop Type

```clarity
;; Administrator configures wheat thresholds
(configure-crop-thresholds 
  "wheat"
  u200    ;; Drought: less than 200mm rainfall
  u800    ;; Flood: more than 800mm rainfall
  20      ;; Frost: below 2.0°C
  350     ;; Heat: above 35.0°C
  u80     ;; Wind: above 80 km/h
)
```

### Farmer Purchasing Insurance

```clarity
;; Farmer purchases wheat insurance
(create-insurance-policy
  u500000     ;; Premium: 0.5 STX
  u5000000    ;; Coverage: 5 STX
  "wheat"     ;; Crop type
  u10         ;; 10 hectares
  u4320       ;; ~30 days coverage (assuming 10-min blocks)
)
```

### Oracle Recording Weather Data

```clarity
;; Oracle submits weather observation
(record-weather-observation
  u123456     ;; Block height
  u150        ;; 150mm rainfall
  u285        ;; 28.5°C average temperature
  u45         ;; 45 km/h max wind
  u1699876543 ;; Unix timestamp
)
```

### Processing a Claim

```clarity
;; Farmer claims payout for drought event at block 123456
(execute-insurance-claim u123456)
```

## Security Considerations

1. **Oracle Trust**: The system relies on authorized oracles for accurate weather data. Oracle selection and management are critical.

2. **Administrator Control**: The administrator has significant control over protocol parameters. Consider implementing multi-signature or DAO governance for production use.

3. **Single Policy Limitation**: Each farmer can only hold one active policy at a time. This prevents complex claim scenarios but may limit flexibility.

4. **Emergency Withdrawals**: The emergency fund withdrawal function should be used cautiously and ideally be replaced with time-locked or multi-signature mechanisms.

5. **Block Height Timing**: Coverage periods are based on block heights, which may not align perfectly with calendar time.