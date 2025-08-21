;; Network Performance Monitoring Smart Contract
;; Streamlined for essential on-chain network monitoring

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-METRICS (err u101))
(define-constant ERR-NODE-NOT-FOUND (err u102))
(define-constant ERR-INVALID-THRESHOLD (err u103))
(define-constant ERR-ALERT-NOT-FOUND (err u104))
(define-constant ERR-DUPLICATE-NODE (err u105))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Core data structures
(define-map network-nodes
  { node-id: (string-ascii 64) }
  {
    name: (string-ascii 128),
    ip-address: (string-ascii 45),
    status: (string-ascii 16),
    created-at: uint,
    last-updated: uint
  }
)

(define-map performance-metrics
  { node-id: (string-ascii 64), timestamp: uint }
  {
    latency-ms: uint,
    packet-loss-percent: uint,
    bandwidth-mbps: uint,
    cpu-usage-percent: uint,
    memory-usage-percent: uint,
    uptime-seconds: uint
  }
)

(define-map performance-thresholds
  { node-id: (string-ascii 64) }
  {
    max-latency-ms: uint,
    max-packet-loss-percent: uint,
    min-bandwidth-mbps: uint,
    max-cpu-usage-percent: uint,
    max-memory-usage-percent: uint,
    min-uptime-seconds: uint
  }
)

(define-map alerts
  { alert-id: uint }
  {
    node-id: (string-ascii 64),
    alert-type: (string-ascii 32),
    severity: (string-ascii 16),
    message: (string-ascii 256),
    timestamp: uint,
    resolved: bool,
    resolved-at: (optional uint)
  }
)

;; Data variables
(define-data-var next-alert-id uint u1)
(define-data-var total-nodes uint u0)
(define-data-var total-alerts uint u0)

;; Core read-only functions
(define-read-only (get-node-info (node-id (string-ascii 64)))
  (map-get? network-nodes { node-id: node-id })
)

(define-read-only (get-latest-metrics (node-id (string-ascii 64)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (map-get? performance-metrics { node-id: node-id, timestamp: current-time })
  )
)

(define-read-only (get-metrics-at-time (node-id (string-ascii 64)) (timestamp uint))
  (map-get? performance-metrics { node-id: node-id, timestamp: timestamp })
)

(define-read-only (get-node-thresholds (node-id (string-ascii 64)))
  (map-get? performance-thresholds { node-id: node-id })
)

(define-read-only (get-alert (alert-id uint))
  (map-get? alerts { alert-id: alert-id })
)

(define-read-only (get-system-stats)
  {
    total-nodes: (var-get total-nodes),
    total-alerts: (var-get total-alerts),
    next-alert-id: (var-get next-alert-id)
  }
)

(define-read-only (is-authorized (caller principal))
  (is-eq caller CONTRACT-OWNER)
)

;; Private helper functions
(define-private (create-alert (node-id (string-ascii 64)) (alert-type (string-ascii 32)) 
  (severity (string-ascii 16)) (message (string-ascii 256)))
  (let ((alert-id (var-get next-alert-id))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (begin
      (map-set alerts
        { alert-id: alert-id }
        {
          node-id: node-id,
          alert-type: alert-type,
          severity: severity,
          message: message,
          timestamp: current-time,
          resolved: false,
          resolved-at: none
        }
      )
      (var-set next-alert-id (+ alert-id u1))
      (var-set total-alerts (+ (var-get total-alerts) u1))
      (ok alert-id)
    )
  )
)

(define-private (check-thresholds (node-id (string-ascii 64)) (metrics {
  latency-ms: uint,
  packet-loss-percent: uint,
  bandwidth-mbps: uint,
  cpu-usage-percent: uint,
  memory-usage-percent: uint,
  uptime-seconds: uint
}))
  (let ((thresholds (unwrap! (get-node-thresholds node-id) (err u0))))
    (begin
      ;; Check latency
      (if (> (get latency-ms metrics) (get max-latency-ms thresholds))
        (begin 
          (unwrap-panic (create-alert node-id "HIGH_LATENCY" "critical" 
            "Latency threshold exceeded"))
          u0)
        u0)
      
      ;; Check packet loss
      (if (> (get packet-loss-percent metrics) (get max-packet-loss-percent thresholds))
        (begin
          (unwrap-panic (create-alert node-id "HIGH_PACKET_LOSS" "critical"
            "Packet loss threshold exceeded"))
          u0)
        u0)
      
      ;; Check bandwidth
      (if (< (get bandwidth-mbps metrics) (get min-bandwidth-mbps thresholds))
        (begin
          (unwrap-panic (create-alert node-id "LOW_BANDWIDTH" "warning"
            "Bandwidth below minimum threshold"))
          u0)
        u0)
      
      ;; Check CPU usage
      (if (> (get cpu-usage-percent metrics) (get max-cpu-usage-percent thresholds))
        (begin
          (unwrap-panic (create-alert node-id "HIGH_CPU" "warning"
            "CPU usage threshold exceeded"))
          u0)
        u0)
      
      ;; Check memory usage
      (if (> (get memory-usage-percent metrics) (get max-memory-usage-percent thresholds))
        (begin
          (unwrap-panic (create-alert node-id "HIGH_MEMORY" "warning"
            "Memory usage threshold exceeded"))
          u0)
        u0)
      
      ;; Check uptime
      (if (< (get uptime-seconds metrics) (get min-uptime-seconds thresholds))
        (begin
          (unwrap-panic (create-alert node-id "LOW_UPTIME" "warning"
            "Node uptime below minimum threshold"))
          u0)
        u0)
      
      (ok true)
    )
  )
)

;; Core public functions
(define-public (register-node (node-id (string-ascii 64)) (name (string-ascii 128)) 
  (ip-address (string-ascii 45)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (begin
      (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRICS)
      (asserts! (> (len name) u0) ERR-INVALID-METRICS)
      (asserts! (> (len ip-address) u0) ERR-INVALID-METRICS)
      (asserts! (is-none (get-node-info node-id)) ERR-DUPLICATE-NODE)
      
      (map-set network-nodes
        { node-id: node-id }
        {
          name: name,
          ip-address: ip-address,
          status: "active",
          created-at: current-time,
          last-updated: current-time
        }
      )
      (var-set total-nodes (+ (var-get total-nodes) u1))
      (ok node-id)
    )
  )
)

(define-public (update-node-status (node-id (string-ascii 64)) (status (string-ascii 16)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (begin
      (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (> (len node-id) u0) ERR-INVALID-METRICS)
      (asserts! (> (len status) u0) ERR-INVALID-METRICS)
      
      (let ((node-info (unwrap! (get-node-info node-id) ERR-NODE-NOT-FOUND)))
        (begin
          (map-set network-nodes
            { node-id: node-id }
            {
              name: (get name node-info),
              ip-address: (get ip-address node-info),
              status: status,
              created-at: (get created-at node-info),
              last-updated: current-time
            }
          )
          (ok true)
        )
      )
    )
  )
)

(define-public (set-performance-thresholds (node-id (string-ascii 64))
  (max-latency-ms uint) (max-packet-loss-percent uint) (min-bandwidth-mbps uint)
  (max-cpu-usage-percent uint) (max-memory-usage-percent uint) 
  (min-uptime-seconds uint))
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (and (<= max-packet-loss-percent u100) 
                   (<= max-cpu-usage-percent u100)
                   (<= max-memory-usage-percent u100)) ERR-INVALID-THRESHOLD)
    (asserts! (> max-latency-ms u0) ERR-INVALID-THRESHOLD)
    (asserts! (> min-bandwidth-mbps u0) ERR-INVALID-THRESHOLD)
    (asserts! (> min-uptime-seconds u0) ERR-INVALID-THRESHOLD)
    
    (map-set performance-thresholds
      { node-id: node-id }
      {
        max-latency-ms: max-latency-ms,
        max-packet-loss-percent: max-packet-loss-percent,
        min-bandwidth-mbps: min-bandwidth-mbps,
        max-cpu-usage-percent: max-cpu-usage-percent,
        max-memory-usage-percent: max-memory-usage-percent,
        min-uptime-seconds: min-uptime-seconds
      }
    )
    (ok true)
  )
)

(define-public (record-performance-metrics (node-id (string-ascii 64))
  (latency-ms uint) (packet-loss-percent uint) (bandwidth-mbps uint)
  (cpu-usage-percent uint) (memory-usage-percent uint) (uptime-seconds uint))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (metrics {
          latency-ms: latency-ms,
          packet-loss-percent: packet-loss-percent,
          bandwidth-mbps: bandwidth-mbps,
          cpu-usage-percent: cpu-usage-percent,
          memory-usage-percent: memory-usage-percent,
          uptime-seconds: uptime-seconds
        }))
    (begin
      (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (asserts! (and (<= packet-loss-percent u100)
                     (<= cpu-usage-percent u100)
                     (<= memory-usage-percent u100)) ERR-INVALID-METRICS)
      
      (map-set performance-metrics
        { node-id: node-id, timestamp: current-time }
        metrics
      )
      
      ;; Check thresholds and create alerts if necessary
      (if (is-some (get-node-thresholds node-id))
        (try! (check-thresholds node-id metrics))
        true)
      
      (ok current-time)
    )
  )
)

(define-public (resolve-alert (alert-id uint))
  (let ((alert-info (unwrap! (get-alert alert-id) ERR-ALERT-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (begin
      (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (is-eq (get resolved alert-info) false) ERR-ALERT-NOT-FOUND)
      
      (map-set alerts
        { alert-id: alert-id }
        (merge alert-info {
          resolved: true,
          resolved-at: (some current-time)
        })
      )
      (ok true)
    )
  )
)

(define-public (remove-node (node-id (string-ascii 64)))
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    
    (map-delete network-nodes { node-id: node-id })
    (map-delete performance-thresholds { node-id: node-id })
    (var-set total-nodes (- (var-get total-nodes) u1))
    (ok true)
  )
)

;; Core monitoring functions
(define-public (get-node-health-score (node-id (string-ascii 64)))
  (let ((metrics (unwrap! (get-latest-metrics node-id) ERR-NODE-NOT-FOUND))
        (thresholds (unwrap! (get-node-thresholds node-id) ERR-NODE-NOT-FOUND)))
    (let ((latency-score (if (<= (get latency-ms metrics) (get max-latency-ms thresholds)) u20 u0))
          (packet-loss-score (if (<= (get packet-loss-percent metrics) 
            (get max-packet-loss-percent thresholds)) u20 u0))
          (bandwidth-score (if (>= (get bandwidth-mbps metrics) (get min-bandwidth-mbps thresholds)) u20 u0))
          (cpu-score (if (<= (get cpu-usage-percent metrics) (get max-cpu-usage-percent thresholds)) u20 u0))
          (memory-score (if (<= (get memory-usage-percent metrics) (get max-memory-usage-percent thresholds)) u20 u0)))
      (ok (+ latency-score packet-loss-score bandwidth-score cpu-score memory-score))
    )
  )
)

(define-public (get-active-alerts-count (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold count-unresolved-alerts (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) { node-id: node-id, count: u0 }))
  )
)

(define-private (count-unresolved-alerts (alert-id uint) (acc { node-id: (string-ascii 64), count: uint }))
  (let ((alert-info (map-get? alerts { alert-id: alert-id })))
    (match alert-info
      alert (if (and (is-eq (get node-id alert) (get node-id acc))
                     (is-eq (get resolved alert) false))
              (merge acc { count: (+ (get count acc) u1) })
              acc)
      acc)
  )
)

;; Additional core monitoring functions
(define-public (get-node-metrics-history (node-id (string-ascii 64)) (start-time uint) (end-time uint))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (asserts! (> end-time start-time) ERR-INVALID-METRICS)
    (ok (fold collect-metrics-in-range 
         (list start-time (+ start-time u300) (+ start-time u600) (+ start-time u900) 
               (+ start-time u1200) (+ start-time u1500) (+ start-time u1800) (+ start-time u2100))
         { node-id: node-id, metrics: (list), end-time: end-time }))
  )
)

(define-private (collect-metrics-in-range (timestamp uint) 
  (acc { node-id: (string-ascii 64), metrics: (list 10 (optional {
    latency-ms: uint, packet-loss-percent: uint, bandwidth-mbps: uint,
    cpu-usage-percent: uint, memory-usage-percent: uint, uptime-seconds: uint
  })), end-time: uint }))
  (if (<= timestamp (get end-time acc))
    (let ((metrics-at-time (map-get? performance-metrics { node-id: (get node-id acc), timestamp: timestamp })))
      (merge acc { 
        metrics: (unwrap-panic (as-max-len? 
          (append (get metrics acc) metrics-at-time) u10))
      }))
    acc)
)

(define-public (get-system-health-summary)
  (let ((total-nodes-count (var-get total-nodes))
        (total-alerts-count (var-get total-alerts)))
    (if (> total-nodes-count u0)
      (let ((active-alerts-count (fold count-all-active-alerts 
             (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 
                   u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
                   u41 u42 u43 u44 u45 u46 u47 u48 u49 u50) u0))
            (health-percentage (if (> active-alerts-count u0)
                               (if (>= (* active-alerts-count u100) (* total-nodes-count u20))
                                 u0
                                 (- u100 (/ (* active-alerts-count u100) (* total-nodes-count u5))))
                               u100)))
        (ok {
          total-nodes: total-nodes-count,
          total-alerts: total-alerts-count,
          active-alerts: active-alerts-count,
          health-percentage: health-percentage,
          status: (if (>= health-percentage u80) "healthy" 
                    (if (>= health-percentage u50) "warning" "critical"))
        }))
      (ok {
        total-nodes: u0,
        total-alerts: u0,
        active-alerts: u0,
        health-percentage: u100,
        status: "no-nodes"
      }))
  )
)

(define-private (count-all-active-alerts (alert-id uint) (acc uint))
  (let ((alert-info (map-get? alerts { alert-id: alert-id })))
    (match alert-info
      alert (if (is-eq (get resolved alert) false)
              (+ acc u1)
              acc)
      acc)
  )
)

(define-public (get-node-alert-history (node-id (string-ascii 64)))
  (begin
    (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
    (ok (fold collect-node-alerts 
         (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
               u21 u22 u23 u24 u25 u26 u27 u28 u29 u30)
         { node-id: node-id, alerts: (list) }))
  )
)

(define-private (collect-node-alerts (alert-id uint) 
  (acc { node-id: (string-ascii 64), alerts: (list 30 uint) }))
  (let ((alert-info (map-get? alerts { alert-id: alert-id })))
    (match alert-info
      alert (if (is-eq (get node-id alert) (get node-id acc))
              (merge acc { 
                alerts: (unwrap-panic (as-max-len? 
                  (append (get alerts acc) alert-id) u30))
              })
              acc)
      acc)
  )
)

(define-public (bulk-update-node-status (node-list (list 10 (string-ascii 64))) (status (string-ascii 16)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (begin
      (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (> (len status) u0) ERR-INVALID-METRICS)
      (ok (fold update-single-node-status node-list { status: status, updated-count: u0, current-time: current-time }))
    )
  )
)

(define-private (update-single-node-status (node-id (string-ascii 64)) 
  (acc { status: (string-ascii 16), updated-count: uint, current-time: uint }))
  (let ((node-info (map-get? network-nodes { node-id: node-id })))
    (match node-info
      node (begin
        (map-set network-nodes
          { node-id: node-id }
          (merge node {
            status: (get status acc),
            last-updated: (get current-time acc)
          })
        )
        (merge acc { updated-count: (+ (get updated-count acc) u1) }))
      acc)
  )
)

(define-public (calculate-average-metrics (node-id (string-ascii 64)) (time-range-seconds uint))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (start-time (- current-time time-range-seconds)))
    (begin
      (asserts! (is-some (get-node-info node-id)) ERR-NODE-NOT-FOUND)
      (ok (fold calculate-metrics-average
           (list start-time (+ start-time u300) (+ start-time u600) (+ start-time u900) 
                 (+ start-time u1200) (+ start-time u1500) (+ start-time u1800) (+ start-time u2100)
                 (+ start-time u2400) (+ start-time u2700))
           { 
             node-id: node-id, 
             total-latency: u0, 
             total-cpu: u0, 
             total-memory: u0, 
             sample-count: u0,
             end-time: current-time
           }))
    )
  )
)

(define-private (calculate-metrics-average (timestamp uint) 
  (acc { node-id: (string-ascii 64), total-latency: uint, total-cpu: uint, 
         total-memory: uint, sample-count: uint, end-time: uint }))
  (if (<= timestamp (get end-time acc))
    (let ((metrics (map-get? performance-metrics { node-id: (get node-id acc), timestamp: timestamp })))
      (match metrics
        data (merge acc {
          total-latency: (+ (get total-latency acc) (get latency-ms data)),
          total-cpu: (+ (get total-cpu acc) (get cpu-usage-percent data)),
          total-memory: (+ (get total-memory acc) (get memory-usage-percent data)),
          sample-count: (+ (get sample-count acc) u1)
        })
        acc))
    acc)
)