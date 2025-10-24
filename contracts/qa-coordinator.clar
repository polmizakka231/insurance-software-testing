(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

(define-data-var test-plan-nonce uint u0)
(define-data-var test-execution-nonce uint u0)
(define-data-var defect-nonce uint u0)

(define-map test-plans
  { plan-id: uint }
  {
    client: principal,
    project-name: (string-ascii 100),
    scope: (string-ascii 200),
    start-date: uint,
    end-date: uint,
    status: (string-ascii 20),
    test-count: uint
  }
)

(define-map test-executions
  { execution-id: uint }
  {
    plan-id: uint,
    tester: principal,
    test-case: (string-ascii 100),
    execution-date: uint,
    status: (string-ascii 20),
    result: (string-ascii 20),
    notes: (string-ascii 200)
  }
)

(define-map defects
  { defect-id: uint }
  {
    execution-id: uint,
    severity: (string-ascii 20),
    priority: (string-ascii 20),
    reported-by: principal,
    reported-date: uint,
    status: (string-ascii 20),
    description: (string-ascii 200),
    resolution: (optional (string-ascii 200))
  }
)

(define-map test-reports
  { plan-id: uint, report-id: uint }
  {
    report-type: (string-ascii 50),
    generated-date: uint,
    tests-passed: uint,
    tests-failed: uint,
    defects-found: uint,
    report-hash: (string-ascii 64)
  }
)

(define-public (create-test-plan (project-name (string-ascii 100)) (scope (string-ascii 200)) (start-date uint) (end-date uint) (test-count uint))
  (let
    (
      (plan-id (+ (var-get test-plan-nonce) u1))
    )
    (asserts! (< start-date end-date) err-invalid-status)
    (asserts! (> test-count u0) err-invalid-status)
    (map-set test-plans
      { plan-id: plan-id }
      {
        client: tx-sender,
        project-name: project-name,
        scope: scope,
        start-date: start-date,
        end-date: end-date,
        status: "planning",
        test-count: test-count
      }
    )
    (var-set test-plan-nonce plan-id)
    (ok plan-id)
  )
)

(define-public (execute-test (plan-id uint) (test-case (string-ascii 100)) (result (string-ascii 20)) (notes (string-ascii 200)))
  (let
    (
      (plan (unwrap! (map-get? test-plans { plan-id: plan-id }) err-not-found))
      (execution-id (+ (var-get test-execution-nonce) u1))
    )
    (asserts! (is-eq (get status plan) "active") err-invalid-status)
    (map-set test-executions
      { execution-id: execution-id }
      {
        plan-id: plan-id,
        tester: tx-sender,
        test-case: test-case,
        execution-date: stacks-block-height,
        status: "completed",
        result: result,
        notes: notes
      }
    )
    (var-set test-execution-nonce execution-id)
    (ok execution-id)
  )
)

(define-public (report-defect (execution-id uint) (severity (string-ascii 20)) (priority (string-ascii 20)) (description (string-ascii 200)))
  (let
    (
      (execution (unwrap! (map-get? test-executions { execution-id: execution-id }) err-not-found))
      (defect-id (+ (var-get defect-nonce) u1))
    )
    (asserts! (is-eq (get result execution) "failed") err-invalid-status)
    (map-set defects
      { defect-id: defect-id }
      {
        execution-id: execution-id,
        severity: severity,
        priority: priority,
        reported-by: tx-sender,
        reported-date: stacks-block-height,
        status: "open",
        description: description,
        resolution: none
      }
    )
    (var-set defect-nonce defect-id)
    (ok defect-id)
  )
)

(define-public (resolve-defect (defect-id uint) (resolution (string-ascii 200)))
  (let
    (
      (defect (unwrap! (map-get? defects { defect-id: defect-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set defects
      { defect-id: defect-id }
      (merge defect { status: "resolved", resolution: (some resolution) })
    )
    (ok true)
  )
)

(define-public (update-plan-status (plan-id uint) (new-status (string-ascii 20)))
  (let
    (
      (plan (unwrap! (map-get? test-plans { plan-id: plan-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client plan)) err-unauthorized)
    (map-set test-plans
      { plan-id: plan-id }
      (merge plan { status: new-status })
    )
    (ok true)
  )
)

(define-public (generate-report (plan-id uint) (report-id uint) (report-type (string-ascii 50)) (passed uint) (failed uint) (defects-count uint) (report-hash (string-ascii 64)))
  (let
    (
      (plan (unwrap! (map-get? test-plans { plan-id: plan-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client plan)) err-unauthorized)
    (map-set test-reports
      { plan-id: plan-id, report-id: report-id }
      {
        report-type: report-type,
        generated-date: stacks-block-height,
        tests-passed: passed,
        tests-failed: failed,
        defects-found: defects-count,
        report-hash: report-hash
      }
    )
    (ok true)
  )
)

(define-read-only (get-test-plan (plan-id uint))
  (ok (map-get? test-plans { plan-id: plan-id }))
)

(define-read-only (get-test-execution (execution-id uint))
  (ok (map-get? test-executions { execution-id: execution-id }))
)

(define-read-only (get-defect (defect-id uint))
  (ok (map-get? defects { defect-id: defect-id }))
)

(define-read-only (get-test-report (plan-id uint) (report-id uint))
  (ok (map-get? test-reports { plan-id: plan-id, report-id: report-id }))
)

(define-read-only (get-plan-count)
  (ok (var-get test-plan-nonce))
)

(define-read-only (get-defect-count)
  (ok (var-get defect-nonce))
)
