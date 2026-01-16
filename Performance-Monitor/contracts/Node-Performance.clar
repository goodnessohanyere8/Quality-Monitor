;; Telecom Infrastructure Monitoring And Analytics Platform Contract
;; A decentralized system for managing telecommunications infrastructure with transparent
;; performance tracking, quality metrics, billing records, and network analytics.
;; Provides immutable audit trails for network operations and customer transactions.

;; Contract deployer becomes the platform administrator with full control
(define-constant contract-owner tx-sender)

;; Error codes for authorization and validation failures
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMETERS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))

;; Validation constraints for input data
(define-constant max-string-size u256)
(define-constant max-uint-value u340282366920938463463374607431768211455)
(define-constant min-positive-value u1)

;; Node operational status values
(define-constant status-active "active")
(define-constant status-pending "pending")
(define-constant status-inactive "inactive")
(define-constant status-maintenance "maint")
(define-constant status-error "error")

;; Infrastructure node type classifications
(define-constant node-type-base-station "base-stat")
(define-constant node-type-cell-tower "cell-tower")
(define-constant node-type-access-point "access-pt")
(define-constant node-type-relay "relay")
(define-constant node-type-gateway "gateway")
(define-constant node-type-other "other")

;; Global platform state tracking
(define-data-var is-platform-active bool true)
(define-data-var total-nodes-registered uint u0)
(define-data-var total-metrics-submitted uint u0)

;; Registry of all network infrastructure nodes with metadata
(define-map network-nodes
  { node-id: (string-ascii 64) }
  {
    node-operator: principal,
    location: (string-ascii 100),
    node-type: (string-ascii 20),
    current-status: (string-ascii 10),
    registered-at-block: uint,
    updated-at-block: uint
  }
)

;; Storage for performance metrics collected from nodes
(define-map performance-metrics
  { metric-id: uint }
  {
    node-id: (string-ascii 64),
    recorded-at: uint,
    signal-strength: uint,
    throughput: uint,
    latency-ms: uint,
    packet-loss: uint,
    uptime: uint,
    submitted-by: principal
  }
)

;; Quality of service assessments for network services
(define-map quality-assessments
  { assessment-id: uint }
  {
    node-id: (string-ascii 64),
    service-type: (string-ascii 30),
    availability: uint,
    reliability: uint,
    response-time: uint,
    satisfaction-score: uint,
    assessed-at: uint,
    assessed-by: principal
  }
)

;; Customer billing and usage transaction records
(define-map billing-records
  { record-id: uint }
  {
    customer: principal,
    node-id: (string-ascii 64),
    billing-period: uint,
    data-used-mb: uint,
    voice-minutes: uint,
    amount-due: uint,
    payment-status: (string-ascii 10),
    created-at: uint
  }
)

;; Aggregated network analytics for reporting periods
(define-map analytics-summary
  { period-id: uint }
  {
    total-traffic: uint,
    avg-latency: uint,
    utilization-rate: uint,
    revenue-total: uint,
    subscriber-count: uint,
    incident-count: uint,
    computed-at: uint
  }
)

;; Access control list for authorized data reporters
(define-map authorized-reporters principal bool)

;; Validates string length is within acceptable bounds
(define-private (is-valid-string-length (str-length uint) (max-length uint))
  (and (> str-length u0) (<= str-length max-length))
)

;; Checks if value is a valid percentage (0-100)
(define-private (is-valid-percentage (value uint))
  (and (>= value u0) (<= value u100))
)

;; Validates numeric value falls within specified range
(define-private (is-within-range (value uint) (min-val uint) (max-val uint))
  (and (>= value min-val) (<= value max-val))
)

;; Verifies node type matches allowed classifications
(define-private (is-valid-node-type (node-type (string-ascii 20)))
  (or 
    (is-eq node-type "base-station")
    (is-eq node-type "cell-tower")
    (is-eq node-type "access-point")
    (is-eq node-type "relay")
    (is-eq node-type "gateway")
    (is-eq node-type "other")
  )
)

;; Checks if status value is permitted
(define-private (is-valid-status (status (string-ascii 10)))
  (or 
    (is-eq status "active")
    (is-eq status "inactive")
    (is-eq status "maintenance")
    (is-eq status "error")
  )
)

;; Converts input to standardized node type constant
(define-private (normalize-node-type (input-type (string-ascii 20)))
  (if (is-eq input-type "base-station") node-type-base-station
    (if (is-eq input-type "cell-tower") node-type-cell-tower
      (if (is-eq input-type "access-point") node-type-access-point
        (if (is-eq input-type "relay") node-type-relay
          (if (is-eq input-type "gateway") node-type-gateway node-type-other)))))
)

;; Converts input to standardized status constant
(define-private (normalize-status (input-status (string-ascii 10)))
  (if (is-eq input-status "active") status-active
    (if (is-eq input-status "inactive") status-inactive
      (if (is-eq input-status "maintenance") status-maintenance status-error)))
)

;; Initializes platform and grants admin permissions
(define-public (setup-platform)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (map-set authorized-reporters contract-owner true)
    (ok true)
  )
)

;; Registers a new infrastructure node in the network
(define-public (register-node 
  (node-id (string-ascii 64))
  (location (string-ascii 100))
  (node-type (string-ascii 20)))
  (let 
    (
      (current-height block-height)
      (existing-node (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-none existing-node) ERR-ALREADY-EXISTS)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-string-length (len location) u100) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-node-type node-type) ERR-INVALID-PARAMETERS)
    
    (map-set network-nodes
      { node-id: node-id }
      {
        node-operator: tx-sender,
        location: location,
        node-type: (normalize-node-type node-type),
        current-status: status-active,
        registered-at-block: current-height,
        updated-at-block: current-height
      }
    )
    (var-set total-nodes-registered (+ (var-get total-nodes-registered) u1))
    (ok true)
  )
)

;; Updates the operational status of an existing node
(define-public (update-node-status 
  (node-id (string-ascii 64))
  (new-status (string-ascii 10)))
  (let 
    (
      (node-data (unwrap! (map-get? network-nodes { node-id: node-id }) ERR-NOT-FOUND))
      (current-height block-height)
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (get node-operator node-data)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-status new-status) ERR-INVALID-PARAMETERS)
    
    (map-set network-nodes
      { node-id: node-id }
      (merge node-data { 
        current-status: (normalize-status new-status),
        updated-at-block: current-height
      })
    )
    (ok true)
  )
)

;; Submits performance metrics for a network node
(define-public (submit-metrics
  (node-id (string-ascii 64))
  (signal-strength uint)
  (throughput uint)
  (latency-ms uint)
  (packet-loss uint)
  (uptime uint))
  (let 
    (
      (next-metric-id (+ (var-get total-metrics-submitted) u1))
      (current-height block-height)
      (node-exists (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some node-exists) ERR-NOT-FOUND)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage signal-strength) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range throughput u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range latency-ms u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage packet-loss) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage uptime) ERR-INVALID-PARAMETERS)
    
    (map-set performance-metrics
      { metric-id: next-metric-id }
      {
        node-id: node-id,
        recorded-at: current-height,
        signal-strength: signal-strength,
        throughput: throughput,
        latency-ms: latency-ms,
        packet-loss: packet-loss,
        uptime: uptime,
        submitted-by: tx-sender
      }
    )
    (var-set total-metrics-submitted next-metric-id)
    (ok next-metric-id)
  )
)

;; Records a quality of service assessment
(define-public (submit-quality-assessment
  (node-id (string-ascii 64))
  (service-type (string-ascii 30))
  (availability uint)
  (reliability uint)
  (response-time uint)
  (satisfaction-score uint))
  (let 
    (
      (assessment-id (+ (var-get total-metrics-submitted) u1000000))
      (current-height block-height)
      (node-exists (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some node-exists) ERR-NOT-FOUND)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-string-length (len service-type) u30) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage availability) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage reliability) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range response-time u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage satisfaction-score) ERR-INVALID-PARAMETERS)
    
    (map-set quality-assessments
      { assessment-id: assessment-id }
      {
        node-id: node-id,
        service-type: service-type,
        availability: availability,
        reliability: reliability,
        response-time: response-time,
        satisfaction-score: satisfaction-score,
        assessed-at: current-height,
        assessed-by: tx-sender
      }
    )
    (ok assessment-id)
  )
)

;; Creates a billing record for customer usage
(define-public (create-billing-record
  (customer principal)
  (node-id (string-ascii 64))
  (billing-period uint)
  (data-used-mb uint)
  (voice-minutes uint)
  (amount-due uint))
  (let 
    (
      (record-id (+ (var-get total-metrics-submitted) u2000000))
      (current-height block-height)
      (node-data (unwrap! (map-get? network-nodes { node-id: node-id }) ERR-NOT-FOUND))
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (get node-operator node-data)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq customer contract-owner)) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range billing-period min-positive-value max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range data-used-mb u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range voice-minutes u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range amount-due min-positive-value max-uint-value) ERR-INVALID-PARAMETERS)
    
    (map-set billing-records
      { record-id: record-id }
      {
        customer: customer,
        node-id: node-id,
        billing-period: billing-period,
        data-used-mb: data-used-mb,
        voice-minutes: voice-minutes,
        amount-due: amount-due,
        payment-status: status-pending,
        created-at: current-height
      }
    )
    (ok record-id)
  )
)

;; Saves aggregated analytics for a reporting period
(define-public (save-analytics-summary
  (period-id uint)
  (total-traffic uint)
  (avg-latency uint)
  (utilization-rate uint)
  (revenue-total uint)
  (subscriber-count uint)
  (incident-count uint))
  (let 
    (
      (current-height block-height)
    )
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-within-range period-id min-positive-value max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range total-traffic u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range avg-latency u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-percentage utilization-rate) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range revenue-total u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range subscriber-count u0 max-uint-value) ERR-INVALID-PARAMETERS)
    (asserts! (is-within-range incident-count u0 max-uint-value) ERR-INVALID-PARAMETERS)
    
    (map-set analytics-summary
      { period-id: period-id }
      {
        total-traffic: total-traffic,
        avg-latency: avg-latency,
        utilization-rate: utilization-rate,
        revenue-total: revenue-total,
        subscriber-count: subscriber-count,
        incident-count: incident-count,
        computed-at: current-height
      }
    )
    (ok true)
  )
)

;; Grants data submission privileges to a principal
(define-public (grant-reporter-access (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq reporter contract-owner)) ERR-INVALID-PARAMETERS)
    (map-set authorized-reporters reporter true)
    (ok true)
  )
)

;; Revokes data submission privileges from a principal
(define-public (revoke-reporter-access (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (var-get is-platform-active) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq reporter contract-owner)) ERR-INVALID-PARAMETERS)
    (map-delete authorized-reporters reporter)
    (ok true)
  )
)

;; Suspends all platform operations for emergency maintenance
(define-public (pause-platform)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (var-set is-platform-active false)
    (ok true)
  )
)

;; Resumes platform operations after maintenance
(define-public (resume-platform)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
    (var-set is-platform-active true)
    (ok true)
  )
)

;; Fetches node details by identifier
(define-read-only (get-node-info (node-id (string-ascii 64)))
  (map-get? network-nodes { node-id: node-id })
)

;; Fetches performance metrics by identifier
(define-read-only (get-metric-data (metric-id uint))
  (map-get? performance-metrics { metric-id: metric-id })
)

;; Fetches quality assessment by identifier
(define-read-only (get-assessment-data (assessment-id uint))
  (map-get? quality-assessments { assessment-id: assessment-id })
)

;; Fetches billing record by identifier
(define-read-only (get-billing-info (record-id uint))
  (map-get? billing-records { record-id: record-id })
)

;; Fetches analytics summary by period identifier
(define-read-only (get-analytics-data (period-id uint))
  (map-get? analytics-summary { period-id: period-id })
)

;; Checks if principal has reporter authorization
(define-read-only (is-authorized-reporter (reporter principal))
  (default-to false (map-get? authorized-reporters reporter))
)

;; Returns comprehensive platform statistics
(define-read-only (get-platform-stats)
  {
    nodes-registered: (var-get total-nodes-registered),
    metrics-submitted: (var-get total-metrics-submitted),
    is-active: (var-get is-platform-active),
    owner: contract-owner
  }
)

;; Returns current platform operational state
(define-read-only (get-platform-status)
  (var-get is-platform-active)
)

;; Returns the platform owner address
(define-read-only (get-contract-owner)
  contract-owner
)