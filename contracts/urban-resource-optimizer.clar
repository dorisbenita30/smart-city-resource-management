;; title: urban-resource-optimizer
;; version: 1.0.0
;; summary: Urban Resource Optimizer for Smart City Management
;; description: Manages city-wide resource allocation including energy distribution,
;;              traffic flow, waste management, and public services through IoT data
;;              integration and intelligent optimization algorithms.

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-DEVICE (err u402))
(define-constant ERR-DEVICE-EXISTS (err u403))
(define-constant ERR-INVALID-DATA (err u404))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u405))
(define-constant ERR-INVALID-ZONE (err u406))
(define-constant ERR-MAINTENANCE-IN-PROGRESS (err u407))

;; System constants
(define-constant MAX-DEVICES u10000)
(define-constant MAX-ZONES u1000)
(define-constant OPTIMIZATION-INTERVAL u144) ;; 144 blocks (~24 hours)
(define-constant MAINTENANCE-THRESHOLD u80)  ;; 80% wear level triggers maintenance
(define-constant CONTRACT-OWNER tx-sender)

;; Resource types
(define-constant RESOURCE-ENERGY u1)
(define-constant RESOURCE-WATER u2)
(define-constant RESOURCE-WASTE u3)
(define-constant RESOURCE-TRAFFIC u4)

;; ========================================
;; DATA VARIABLES
;; ========================================

(define-data-var total-devices uint u0)
(define-data-var total-zones uint u0)
(define-data-var last-optimization-block uint u0)
(define-data-var system-status bool true)
(define-data-var emergency-mode bool false)

;; ========================================
;; DATA MAPS
;; ========================================

;; IoT Device Registry
(define-map iot-devices
  { device-id: (string-ascii 32) }
  {
    owner: principal,
    device-type: uint,
    zone-id: uint,
    status: bool,
    registered-at: uint,
    last-update: uint,
    reliability-score: uint
  }
)

;; Resource Allocation Maps
(define-map resource-allocation
  { zone-id: uint, resource-type: uint }
  {
    current-allocation: uint,
    demand-forecast: uint,
    efficiency-rating: uint,
    last-optimization: uint
  }
)

;; Energy Grid State
(define-map energy-grid
  { zone-id: uint }
  {
    total-capacity: uint,
    current-usage: uint,
    renewable-percentage: uint,
    peak-demand: uint,
    grid-stability: uint,
    carbon-offset: uint
  }
)

;; Traffic Flow Management
(define-map traffic-zones
  { zone-id: uint }
  {
    vehicle-count: uint,
    average-speed: uint,
    congestion-level: uint,
    optimal-routes: (list 10 uint),
    signal-timing: uint,
    last-updated: uint
  }
)

;; Infrastructure Monitoring
(define-map infrastructure-assets
  { asset-id: (string-ascii 32) }
  {
    asset-type: uint,
    zone-id: uint,
    condition-score: uint,
    maintenance-due: uint,
    operational-status: bool,
    installation-date: uint,
    warranty-expires: uint
  }
)

;; Real-time Resource Data
(define-map resource-sensors
  { device-id: (string-ascii 32) }
  {
    current-reading: uint,
    timestamp: uint,
    quality-indicator: uint,
    calibration-date: uint,
    alert-threshold: uint
  }
)

;; Analytics and Reporting
(define-map zone-analytics
  { zone-id: uint }
  {
    efficiency-score: uint,
    cost-savings: uint,
    carbon-reduction: uint,
    citizen-satisfaction: uint,
    resource-utilization: uint,
    maintenance-costs: uint
  }
)

;; ========================================
;; UTILITY FUNCTIONS
;; ========================================

(define-private (calculate-reliability (quality uint))
  (if (>= quality u90)
    u100
    (if (>= quality u70)
      u80
      u60
    )
  )
)

(define-private (calculate-optimal-energy (zone-id uint) (renewable uint) (demand uint))
  (let ((base-allocation (min renewable demand)))
    (+ base-allocation (/ (* demand u10) u100)) ;; Add 10% buffer
  )
)

(define-private (calculate-renewable-percentage (renewable uint) (total uint))
  (if (> total u0)
    (/ (* renewable u100) total)
    u0
  )
)

(define-private (calculate-grid-stability (allocation uint) (demand uint))
  (let ((ratio (if (> demand u0) (/ (* allocation u100) demand) u100)))
    (if (and (>= ratio u90) (<= ratio u110))
      u100
      (if (and (>= ratio u80) (<= ratio u120))
        u80
        u60
      )
    )
  )
)

(define-private (calculate-carbon-offset (renewable-pct uint) (usage uint))
  (/ (* renewable-pct usage) u100)
)

(define-private (calculate-efficiency (allocation uint) (demand uint))
  (if (> demand u0)
    (let ((waste (if (> allocation demand) (- allocation demand) u0)))
      (/ (* (- allocation waste) u100) allocation)
    )
    u100
  )
)

(define-private (calculate-congestion-level (vehicles uint) (speed uint))
  (if (< speed u30) ;; Speed below 30 indicates congestion
    (+ u50 (/ (* vehicles u50) u1000)) ;; Base congestion + vehicle density factor
    (/ vehicles u20) ;; Light congestion calculation
  )
)

(define-private (calculate-optimal-signal-timing (vehicles uint) (congestion uint))
  (if (> congestion u70)
    u120 ;; Extended timing for high congestion
    (if (> congestion u30)
      u90  ;; Standard timing for moderate congestion
      u60  ;; Short timing for light traffic
    )
  )
)

(define-private (calculate-traffic-efficiency (speed uint) (congestion uint))
  (let ((speed-factor (min u100 (/ (* speed u100) u60)))
        (congestion-penalty (/ congestion u2)))
    (if (> speed-factor congestion-penalty)
      (- speed-factor congestion-penalty)
      u10
    )
  )
)

(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (min (a uint) (b uint))
  (if (< a b) a b)
)

;; ========================================
;; AUTHORIZATION FUNCTIONS
;; ========================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-system-active)
  (and (var-get system-status) (not (var-get emergency-mode)))
)

;; ========================================
;; IOT DEVICE MANAGEMENT
;; ========================================

(define-public (register-iot-device 
  (device-id (string-ascii 32))
  (device-type uint)
  (zone-id uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (< (var-get total-devices) MAX-DEVICES) ERR-INVALID-DEVICE)
    (asserts! (is-none (map-get? iot-devices {device-id: device-id})) ERR-DEVICE-EXISTS)
    (asserts! (< zone-id MAX-ZONES) ERR-INVALID-ZONE)
    
    (map-set iot-devices
      {device-id: device-id}
      {
        owner: tx-sender,
        device-type: device-type,
        zone-id: zone-id,
        status: true,
        registered-at: block-height,
        last-update: block-height,
        reliability-score: u100
      }
    )
    
    (var-set total-devices (+ (var-get total-devices) u1))
    (ok device-id)
  )
)

(define-public (update-device-status
  (device-id (string-ascii 32))
  (status bool))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-some (map-get? iot-devices {device-id: device-id})) ERR-INVALID-DEVICE)
    
    (map-set iot-devices
      {device-id: device-id}
      (merge 
        (unwrap-panic (map-get? iot-devices {device-id: device-id}))
        {status: status, last-update: block-height}
      )
    )
    (ok true)
  )
)

;; ========================================
;; RESOURCE DATA PROCESSING
;; ========================================

(define-public (update-resource-data
  (device-id (string-ascii 32))
  (reading uint)
  (quality uint))
  (let ((device (unwrap! (map-get? iot-devices {device-id: device-id}) ERR-INVALID-DEVICE)))
    (begin
      (asserts! (is-system-active) ERR-UNAUTHORIZED)
      (asserts! (get status device) ERR-INVALID-DEVICE)
      (asserts! (<= quality u100) ERR-INVALID-DATA)
      
      (map-set resource-sensors
        {device-id: device-id}
        {
          current-reading: reading,
          timestamp: block-height,
          quality-indicator: quality,
          calibration-date: block-height,
          alert-threshold: (* reading u120)
        }
      )
      
      ;; Update device reliability based on data quality
      (let ((new-reliability (calculate-reliability quality)))
        (map-set iot-devices
          {device-id: device-id}
          (merge device {reliability-score: new-reliability, last-update: block-height})
        )
      )
      
      (ok reading)
    )
  )
)

;; ========================================
;; ENERGY GRID OPTIMIZATION
;; ========================================

(define-public (optimize-energy-distribution
  (zone-id uint)
  (renewable-input uint)
  (demand-forecast uint))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-system-active) ERR-UNAUTHORIZED)
    (asserts! (< zone-id MAX-ZONES) ERR-INVALID-ZONE)
    
    (let ((current-grid (default-to
      {total-capacity: u0, current-usage: u0, renewable-percentage: u0,
       peak-demand: u0, grid-stability: u0, carbon-offset: u0}
      (map-get? energy-grid {zone-id: zone-id}))))
      
      (let ((optimized-allocation (calculate-optimal-energy zone-id renewable-input demand-forecast))
            (new-renewable-pct (calculate-renewable-percentage renewable-input demand-forecast)))
        
        (map-set energy-grid
          {zone-id: zone-id}
          {
            total-capacity: (get total-capacity current-grid),
            current-usage: optimized-allocation,
            renewable-percentage: new-renewable-pct,
            peak-demand: (max demand-forecast (get peak-demand current-grid)),
            grid-stability: (calculate-grid-stability optimized-allocation demand-forecast),
            carbon-offset: (calculate-carbon-offset new-renewable-pct optimized-allocation)
          }
        )
        
        (map-set resource-allocation
          {zone-id: zone-id, resource-type: RESOURCE-ENERGY}
          {
            current-allocation: optimized-allocation,
            demand-forecast: demand-forecast,
            efficiency-rating: (calculate-efficiency optimized-allocation demand-forecast),
            last-optimization: block-height
          }
        )
        
        (ok optimized-allocation)
      )
    )
  )
)

;; ========================================
;; TRAFFIC FLOW MANAGEMENT
;; ========================================

(define-public (update-traffic-flow
  (zone-id uint)
  (vehicle-count uint)
  (avg-speed uint)
  (optimal-routes (list 10 uint)))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (< zone-id MAX-ZONES) ERR-INVALID-ZONE)
    
    (let ((congestion (calculate-congestion-level vehicle-count avg-speed))
          (signal-timing (calculate-optimal-signal-timing vehicle-count congestion)))
      
      (map-set traffic-zones
        {zone-id: zone-id}
        {
          vehicle-count: vehicle-count,
          average-speed: avg-speed,
          congestion-level: congestion,
          optimal-routes: optimal-routes,
          signal-timing: signal-timing,
          last-updated: block-height
        }
      )
      
      (map-set resource-allocation
        {zone-id: zone-id, resource-type: RESOURCE-TRAFFIC}
        {
          current-allocation: vehicle-count,
          demand-forecast: (+ vehicle-count (/ vehicle-count u10)), ;; 10% growth forecast
          efficiency-rating: (calculate-traffic-efficiency avg-speed congestion),
          last-optimization: block-height
        }
      )
      
      (ok congestion)
    )
  )
)

;; ========================================
;; INFRASTRUCTURE MONITORING
;; ========================================

(define-public (schedule-maintenance
  (asset-id (string-ascii 32))
  (maintenance-type uint)
  (priority-level uint))
  (let ((asset (unwrap! (map-get? infrastructure-assets {asset-id: asset-id}) ERR-INVALID-DEVICE)))
    (begin
      (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
      (asserts! (<= (get condition-score asset) MAINTENANCE-THRESHOLD) ERR-MAINTENANCE-IN-PROGRESS)
      
      (let ((maintenance-due-block (+ block-height (* priority-level u144))))
        (map-set infrastructure-assets
          {asset-id: asset-id}
          (merge asset 
            {
              maintenance-due: maintenance-due-block,
              operational-status: false
            }
          )
        )
        
        (ok maintenance-due-block)
      )
    )
  )
)

(define-public (update-asset-condition
  (asset-id (string-ascii 32))
  (condition-score uint))
  (let ((asset (unwrap! (map-get? infrastructure-assets {asset-id: asset-id}) ERR-INVALID-DEVICE)))
    (begin
      (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
      (asserts! (<= condition-score u100) ERR-INVALID-DATA)
      
      (map-set infrastructure-assets
        {asset-id: asset-id}
        (merge asset 
          {
            condition-score: condition-score,
            operational-status: (> condition-score u20)
          }
        )
      )
      
      (ok condition-score)
    )
  )
)

;; ========================================
;; ANALYTICS AND REPORTING
;; ========================================

(define-read-only (get-resource-analytics (zone-id uint))
  (map-get? zone-analytics {zone-id: zone-id})
)

(define-read-only (get-energy-grid-status (zone-id uint))
  (map-get? energy-grid {zone-id: zone-id})
)

(define-read-only (get-traffic-status (zone-id uint))
  (map-get? traffic-zones {zone-id: zone-id})
)

(define-read-only (get-device-info (device-id (string-ascii 32)))
  (map-get? iot-devices {device-id: device-id})
)

(define-read-only (get-system-overview)
  {
    total-devices: (var-get total-devices),
    total-zones: (var-get total-zones),
    system-status: (var-get system-status),
    last-optimization: (var-get last-optimization-block),
    emergency-mode: (var-get emergency-mode)
  }
)

