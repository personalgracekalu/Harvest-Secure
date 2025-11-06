;; WeatherShield: Decentralized Parametric Crop Insurance Protocol Contract
;;
;; WeatherShield is a blockchain-based agricultural insurance platform that automates
;; crop protection payments through weather-indexed parametric triggers. By leveraging
;; oracle-verified meteorological data, the protocol eliminates traditional insurance
;; claim delays and provides instant compensation to farmers when environmental conditions
;; breach predefined thresholds. The system supports multiple crop types with customizable
;; risk parameters and enables transparent, trustless insurance coverage for agricultural
;; producers worldwide.

;; Protocol administration and governance variables
(define-data-var protocol-administrator principal tx-sender)
(define-data-var minimum-policy-premium uint u100000)
(define-data-var claim-processing-fee uint u10000)
(define-data-var protocol-operational-status bool true)

;; Transaction validation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-DUPLICATE-POLICY (err u101))
(define-constant ERR-POLICY-NOT-FOUND (err u102))
(define-constant ERR-COVERAGE-PERIOD-ENDED (err u103))
(define-constant ERR-INACTIVE-POLICY (err u104))
(define-constant ERR-PAYOUT-ALREADY-EXECUTED (err u105))
(define-constant ERR-PREMIUM-BELOW-MINIMUM (err u106))
(define-constant ERR-PROTOCOL-SUSPENDED (err u107))
(define-constant ERR-INVALID-INPUT-DATA (err u108))
(define-constant ERR-ORACLE-NOT-AUTHORIZED (err u109))
(define-constant ERR-WEATHER-DATA-EXISTS (err u110))
(define-constant ERR-WEATHER-DATA-MISSING (err u111))
(define-constant ERR-CROP-CONFIGURATION-MISSING (err u112))
(define-constant ERR-ORACLE-ALREADY-REGISTERED (err u113))
(define-constant ERR-UNSUPPORTED-CROP-TYPE (err u114))
(define-constant ERR-THRESHOLD-CONFIGURATION-INVALID (err u115))

;; Agricultural insurance policy storage mapping farmer addresses to policy details
(define-map farmer-insurance-policies
  principal
  {
    total-premium-amount: uint,
    maximum-coverage-amount: uint,
    insured-crop-variety: (string-ascii 20),
    total-hectares-insured: uint,
    coverage-start-block: uint,
    coverage-end-block: uint,
    policy-currently-active: bool,
    payout-claim-settled: bool
  }
)

;; Meteorological data records indexed by blockchain block height
(define-map blockchain-weather-records
  uint
  {
    total-rainfall-millimeters: uint,
    average-temperature-scaled: int,
    maximum-wind-speed-kmh: uint,
    reporting-oracle-address: principal,
    observation-unix-timestamp: uint
  }
)

;; Registry of authorized weather data providers
(define-map authorized-weather-oracles principal bool)

;; Crop-specific environmental thresholds that trigger insurance payouts
(define-map crop-environmental-thresholds
  (string-ascii 20)
  {
    drought-threshold-mm: uint,
    flood-threshold-mm: uint,
    frost-threshold-scaled: int,
    heat-stress-threshold-scaled: int,
    wind-damage-threshold-kmh: uint
  }
)

;; Retrieves the current protocol administrator address
(define-read-only (get-protocol-administrator)
  (var-get protocol-administrator)
)

;; Fetches complete insurance policy details for a specific farmer
(define-read-only (get-farmer-policy-details (farmer-address principal))
  (map-get? farmer-insurance-policies farmer-address)
)

;; Retrieves meteorological observations recorded at a specific block height
(define-read-only (get-weather-observation-at-block (block-number uint))
  (map-get? blockchain-weather-records block-number)
)

;; Checks whether a weather oracle has authorization to submit data
(define-read-only (is-weather-oracle-authorized (oracle-address principal))
  (default-to false (map-get? authorized-weather-oracles oracle-address))
)

;; Retrieves environmental trigger thresholds for a specific crop variety
(define-read-only (get-crop-threshold-configuration (crop-variety (string-ascii 20)))
  (map-get? crop-environmental-thresholds crop-variety)
)

;; Returns the current operational status of the insurance protocol
(define-read-only (is-protocol-operational)
  (var-get protocol-operational-status)
)

;; Aggregates all protocol configuration parameters into a single response
(define-read-only (get-complete-protocol-configuration)
  {
    minimum-premium-requirement: (var-get minimum-policy-premium),
    claim-processing-fee-amount: (var-get claim-processing-fee),
    system-operational: (var-get protocol-operational-status),
    administrator-address: (var-get protocol-administrator)
  }
)

;; Evaluates whether a farmer's claim meets all eligibility requirements for payout
(define-read-only (evaluate-payout-eligibility 
    (farmer-address principal) 
    (weather-block-height uint))
  (let (
    (policy-information (map-get? farmer-insurance-policies farmer-address))
    (weather-information (map-get? blockchain-weather-records weather-block-height))
  )
    (match policy-information
      current-policy
      (match weather-information
        recorded-weather
        (match (map-get? crop-environmental-thresholds (get insured-crop-variety current-policy))
          threshold-config
          (and
            ;; Verify policy is active and unpaid
            (get policy-currently-active current-policy)
            (not (get payout-claim-settled current-policy))
            ;; Confirm weather event occurred during coverage period
            (>= weather-block-height (get coverage-start-block current-policy))
            (<= weather-block-height (get coverage-end-block current-policy))
            ;; Check if any environmental threshold was breached
            (or
              ;; Insufficient rainfall causing drought stress
              (< (get total-rainfall-millimeters recorded-weather) 
                 (get drought-threshold-mm threshold-config))
              ;; Excessive rainfall causing flood damage
              (> (get total-rainfall-millimeters recorded-weather) 
                 (get flood-threshold-mm threshold-config))
              ;; Freezing temperatures causing frost damage
              (< (get average-temperature-scaled recorded-weather) 
                 (get frost-threshold-scaled threshold-config))
              ;; Extreme heat causing crop stress
              (> (get average-temperature-scaled recorded-weather) 
                 (get heat-stress-threshold-scaled threshold-config))
              ;; High winds causing physical crop damage
              (> (get maximum-wind-speed-kmh recorded-weather) 
                 (get wind-damage-threshold-kmh threshold-config))
            )
          )
          false
        )
        false
      )
      false
    )
  )
)

;; Computes prorated refund amount when farmer cancels policy early
(define-read-only (compute-policy-cancellation-refund 
    (farmer-address principal) 
    (current-block-height uint))
  (match (map-get? farmer-insurance-policies farmer-address)
    existing-policy
    (let (
      (complete-coverage-duration 
        (- (get coverage-end-block existing-policy) 
           (get coverage-start-block existing-policy)))
      (remaining-coverage-blocks 
        (- (get coverage-end-block existing-policy) 
           current-block-height))
    )
      (if (> remaining-coverage-blocks u0)
        (/ (* (get total-premium-amount existing-policy) remaining-coverage-blocks) 
           complete-coverage-duration)
        u0)
    )
    u0
  )
)

;; Enables farmers to purchase new parametric insurance coverage
(define-public (create-insurance-policy
    (premium-payment uint)
    (coverage-limit uint)
    (crop-type (string-ascii 20))
    (insured-area uint)
    (coverage-duration uint))
  (let (
    (policy-expiration-block (+ block-height coverage-duration))
  )
    ;; Validate protocol is operational and accepting new policies
    (asserts! (var-get protocol-operational-status) ERR-PROTOCOL-SUSPENDED)
    ;; Ensure farmer doesn't already have an active policy
    (asserts! (is-none (map-get? farmer-insurance-policies tx-sender)) ERR-DUPLICATE-POLICY)
    ;; Verify premium meets minimum threshold
    (asserts! (>= premium-payment (var-get minimum-policy-premium)) ERR-PREMIUM-BELOW-MINIMUM)
    ;; Confirm coverage exceeds premium to ensure fair pricing
    (asserts! (> coverage-limit premium-payment) ERR-INVALID-INPUT-DATA)
    ;; Validate insured area is positive
    (asserts! (> insured-area u0) ERR-INVALID-INPUT-DATA)
    ;; Ensure coverage duration is positive
    (asserts! (> coverage-duration u0) ERR-INVALID-INPUT-DATA)
    ;; Verify crop type has configured risk thresholds
    (asserts! (is-some (map-get? crop-environmental-thresholds crop-type)) ERR-UNSUPPORTED-CROP-TYPE)
    
    ;; Transfer premium from farmer to protocol contract
    (try! (stx-transfer? premium-payment tx-sender (as-contract tx-sender)))
    
    ;; Create and store new insurance policy record
    (map-set farmer-insurance-policies tx-sender {
      total-premium-amount: premium-payment,
      maximum-coverage-amount: coverage-limit,
      insured-crop-variety: crop-type,
      total-hectares-insured: insured-area,
      coverage-start-block: block-height,
      coverage-end-block: policy-expiration-block,
      policy-currently-active: true,
      payout-claim-settled: false
    })
    
    (ok true)
  )
)

;; Processes insurance claim and executes automatic payout if conditions met
(define-public (execute-insurance-claim (triggering-weather-block uint))
  (let (
    (claimant-address tx-sender)
    (claimant-policy (map-get? farmer-insurance-policies claimant-address))
  )
    ;; Confirm protocol is operational
    (asserts! (var-get protocol-operational-status) ERR-PROTOCOL-SUSPENDED)
    ;; Verify farmer has an existing policy
    (asserts! (is-some claimant-policy) ERR-POLICY-NOT-FOUND)
    
    (let (
      (policy-details (unwrap-panic claimant-policy))
    )
      ;; Validate policy is currently active
      (asserts! (get policy-currently-active policy-details) ERR-INACTIVE-POLICY)
      ;; Ensure payout hasn't been claimed already
      (asserts! (not (get payout-claim-settled policy-details)) ERR-PAYOUT-ALREADY-EXECUTED)
      ;; Verify weather event occurred after coverage started
      (asserts! (<= (get coverage-start-block policy-details) triggering-weather-block) ERR-INVALID-INPUT-DATA)
      ;; Confirm weather event occurred before coverage ended
      (asserts! (>= (get coverage-end-block policy-details) triggering-weather-block) ERR-COVERAGE-PERIOD-ENDED)
      ;; Check that weather data exists for specified block
      (asserts! (is-some (map-get? blockchain-weather-records triggering-weather-block)) ERR-WEATHER-DATA-MISSING)
      
      ;; Evaluate if weather conditions meet payout criteria
      (asserts! (evaluate-payout-eligibility claimant-address triggering-weather-block) ERR-INVALID-INPUT-DATA)
      
      ;; Collect claim processing fee from farmer
      (try! (stx-transfer? (var-get claim-processing-fee) tx-sender (as-contract tx-sender)))
      
      ;; Transfer insurance payout to farmer
      (try! (as-contract (stx-transfer? (get maximum-coverage-amount policy-details) tx-sender claimant-address)))
      
      ;; Update policy to reflect claim settlement
      (map-set farmer-insurance-policies claimant-address 
        (merge policy-details { payout-claim-settled: true }))
      
      (ok true)
    )
  )
)

;; Allows farmers to terminate policy early and receive prorated refund
;; @returns: Success boolean or error code
(define-public (terminate-policy-early)
  (let (
    (policy-holder-address tx-sender)
    (holder-policy (map-get? farmer-insurance-policies policy-holder-address))
  )
    ;; Verify protocol is operational
    (asserts! (var-get protocol-operational-status) ERR-PROTOCOL-SUSPENDED)
    ;; Confirm policy exists for this farmer
    (asserts! (is-some holder-policy) ERR-POLICY-NOT-FOUND)
    
    (let (
      (policy-details (unwrap-panic holder-policy))
      (refund-amount (compute-policy-cancellation-refund policy-holder-address block-height))
    )
      ;; Ensure policy is currently active
      (asserts! (get policy-currently-active policy-details) ERR-INACTIVE-POLICY)
      ;; Verify no claim has been paid out
      (asserts! (not (get payout-claim-settled policy-details)) ERR-PAYOUT-ALREADY-EXECUTED)
      
      ;; Transfer prorated refund if amount is positive
      (if (> refund-amount u0)
        (try! (as-contract (stx-transfer? refund-amount tx-sender policy-holder-address)))
        true)
      
      ;; Mark policy as inactive
      (map-set farmer-insurance-policies policy-holder-address 
        (merge policy-details { policy-currently-active: false }))
      
      (ok true)
    )
  )
)

;; Enables authorized oracles to record weather observations on-chain
(define-public (record-weather-observation
    (observation-block uint)
    (rainfall-amount uint)
    (temperature-reading int)
    (wind-speed-measurement uint)
    (measurement-timestamp uint))
  (let (
    (submitting-oracle tx-sender)
  )
    ;; Confirm protocol is accepting data submissions
    (asserts! (var-get protocol-operational-status) ERR-PROTOCOL-SUSPENDED)
    ;; Verify submitter is authorized oracle
    (asserts! (is-weather-oracle-authorized submitting-oracle) ERR-ORACLE-NOT-AUTHORIZED)
    ;; Prevent duplicate weather data for same block
    (asserts! (is-none (map-get? blockchain-weather-records observation-block)) ERR-WEATHER-DATA-EXISTS)
    
    ;; Validate weather measurement ranges
    (asserts! (>= rainfall-amount u0) ERR-INVALID-INPUT-DATA)
    (asserts! (>= wind-speed-measurement u0) ERR-INVALID-INPUT-DATA)
    (asserts! (>= measurement-timestamp u0) ERR-INVALID-INPUT-DATA)
    ;; Temperature range check: -50C to 100C (scaled by 10)
    (asserts! (and (>= temperature-reading (- 0 500)) 
                   (<= temperature-reading 1000)) ERR-INVALID-INPUT-DATA)
    
    ;; Store weather observation in blockchain records
    (map-set blockchain-weather-records observation-block {
      total-rainfall-millimeters: rainfall-amount,
      average-temperature-scaled: temperature-reading,
      maximum-wind-speed-kmh: wind-speed-measurement,
      reporting-oracle-address: submitting-oracle,
      observation-unix-timestamp: measurement-timestamp
    })
    
    (ok true)
  )
)

;; Grants weather oracle status to a new data provider
(define-public (register-weather-oracle (new-oracle-address principal))
  (begin
    ;; Verify caller is protocol administrator
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Prevent duplicate oracle registration
    (asserts! (not (is-weather-oracle-authorized new-oracle-address)) ERR-ORACLE-ALREADY-REGISTERED)
    
    ;; Add oracle to authorized registry
    (map-set authorized-weather-oracles new-oracle-address true)
    (ok true)
  )
)

;; Revokes oracle authorization from a data provider
(define-public (deauthorize-weather-oracle (oracle-to-remove principal))
  (begin
    ;; Verify caller is protocol administrator
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Confirm oracle is currently authorized
    (asserts! (is-weather-oracle-authorized oracle-to-remove) ERR-ORACLE-NOT-AUTHORIZED)
    
    ;; Remove oracle from authorized registry
    (map-delete authorized-weather-oracles oracle-to-remove)
    (ok true)
  )
)

;; Configures environmental risk thresholds for a specific crop variety
(define-public (configure-crop-thresholds
    (crop-identifier (string-ascii 20))
    (minimum-rainfall uint)
    (maximum-rainfall uint)
    (minimum-temperature int)
    (maximum-temperature int)
    (maximum-wind uint))
  (begin
    ;; Verify caller has administrative privileges
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Validate rainfall thresholds are logically ordered
    (asserts! (> maximum-rainfall minimum-rainfall) ERR-THRESHOLD-CONFIGURATION-INVALID)
    ;; Validate temperature thresholds are logically ordered
    (asserts! (< minimum-temperature maximum-temperature) ERR-THRESHOLD-CONFIGURATION-INVALID)
    ;; Ensure wind threshold is positive
    (asserts! (> maximum-wind u0) ERR-THRESHOLD-CONFIGURATION-INVALID)
    ;; Prevent empty crop identifier
    (asserts! (not (is-eq crop-identifier "")) ERR-UNSUPPORTED-CROP-TYPE)
    ;; Ensure minimum rainfall is non-negative
    (asserts! (>= minimum-rainfall u0) ERR-THRESHOLD-CONFIGURATION-INVALID)
    
    ;; Store crop-specific risk configuration
    (map-set crop-environmental-thresholds crop-identifier {
      drought-threshold-mm: minimum-rainfall,
      flood-threshold-mm: maximum-rainfall,
      frost-threshold-scaled: minimum-temperature,
      heat-stress-threshold-scaled: maximum-temperature,
      wind-damage-threshold-kmh: maximum-wind
    })
    (ok true)
  )
)

;; Updates the minimum premium requirement for new policies

(define-public (update-minimum-premium-requirement (new-minimum-amount uint))
  (begin
    ;; Verify administrative authorization
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Ensure minimum is positive
    (asserts! (> new-minimum-amount u0) ERR-INVALID-INPUT-DATA)
    
    ;; Update minimum premium configuration
    (var-set minimum-policy-premium new-minimum-amount)
    (ok true)
  )
)

;; Adjusts the fee charged when processing claims
(define-public (update-claim-processing-fee (new-fee-amount uint))
  (begin
    ;; Verify administrative authorization
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Allow zero fees if desired
    (asserts! (>= new-fee-amount u0) ERR-INVALID-INPUT-DATA)
    
    ;; Update processing fee configuration
    (var-set claim-processing-fee new-fee-amount)
    (ok true)
  )
)

;; Enables or disables all protocol operations
(define-public (modify-protocol-operational-status (new-operational-status bool))
  (begin
    ;; Verify administrative authorization
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Update system operational status
    (var-set protocol-operational-status new-operational-status)
    (ok true)
  )
)

;; Transfers protocol administrative control to new address
(define-public (transfer-administrative-control (successor-admin principal))
  (begin
    ;; Verify current administrator is making transfer
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Prevent transferring to self
    (asserts! (not (is-eq successor-admin tx-sender)) ERR-INVALID-INPUT-DATA)
    
    ;; Update administrator address
    (var-set protocol-administrator successor-admin)
    (ok true)
  )
)

;; Allows administrator to withdraw protocol funds in emergency situations
(define-public (execute-emergency-fund-withdrawal (withdrawal-amount uint))
  (begin
    ;; Verify administrative authorization
    (asserts! (is-eq tx-sender (var-get protocol-administrator)) ERR-UNAUTHORIZED-ACCESS)
    ;; Ensure withdrawal amount is positive
    (asserts! (> withdrawal-amount u0) ERR-INVALID-INPUT-DATA)
    
    ;; Transfer funds from contract to administrator
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender (var-get protocol-administrator))))
    (ok true)
  )
)