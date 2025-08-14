;; Title: BitLend - Intelligent Credit Ecosystem for Bitcoin DeFi
;;
;; Summary: Revolutionary peer-to-peer lending platform with dynamic risk assessment and 
;;          algorithmic credit evolution built natively on the Bitcoin blockchain
;;
;; Description: BitLend transforms traditional lending by introducing a self-evolving 
;;              credit system that rewards consistent borrowers with progressive benefits. 
;;              Through advanced on-chain analytics, users unlock enhanced borrowing capacity, 
;;              reduced collateral requirements, and preferential interest rates. The protocol 
;;              creates a transparent, trustless lending environment where reputation becomes 
;;              a valuable, transferable asset within the broader Bitcoin DeFi landscape.

;; CONTRACT ADMINISTRATION

(define-constant CONTRACT-OWNER tx-sender)

;; ERROR CODES

(define-constant ERR-UNAUTHORIZED (err u1))
(define-constant ERR-INSUFFICIENT-BALANCE (err u2))
(define-constant ERR-INVALID-AMOUNT (err u3))
(define-constant ERR-LOAN-NOT-FOUND (err u4))
(define-constant ERR-LOAN-DEFAULTED (err u5))
(define-constant ERR-INSUFFICIENT-SCORE (err u6))
(define-constant ERR-ACTIVE-LOAN (err u7))
(define-constant ERR-NOT-DUE (err u8))
(define-constant ERR-INVALID-DURATION (err u9))
(define-constant ERR-INVALID-LOAN-ID (err u10))

;; CREDIT SCORE PARAMETERS

(define-constant MIN-SCORE u50) ;; Minimum possible credit score
(define-constant MAX-SCORE u100) ;; Maximum possible credit score  
(define-constant MIN-LOAN-SCORE u70) ;; Minimum score required for loan eligibility

;; DATA MAPS

;; Comprehensive user credit profiles with complete transaction history
(define-map UserScores
  { user: principal }
  {
    score: uint, ;; Current credit score (50-100)
    total-borrowed: uint, ;; Lifetime amount borrowed in STX
    total-repaid: uint, ;; Lifetime amount repaid in STX
    loans-taken: uint, ;; Total count of loans initiated
    loans-repaid: uint, ;; Count of successfully repaid loans
    last-update: uint, ;; Block height of last profile update
  }
)

;; Complete loan records with detailed repayment tracking
(define-map Loans
  { loan-id: uint }
  {
    borrower: principal, ;; Loan recipient address
    amount: uint, ;; Principal loan amount in STX
    collateral: uint, ;; Collateral amount locked in STX
    due-height: uint, ;; Block height when repayment is due
    interest-rate: uint, ;; Applied interest rate percentage
    is-active: bool, ;; Current loan activity status
    is-defaulted: bool, ;; Default status indicator
    repaid-amount: uint, ;; Cumulative repayment amount
  }
)

;; Active loan tracking for efficient user queries
(define-map UserLoans
  { user: principal }
  { active-loans: (list 20 uint) } ;; Active loan IDs (maximum 20 concurrent)
)

;; STATE VARIABLES

(define-data-var next-loan-id uint u0) ;; Auto-incrementing loan identifier
(define-data-var total-stx-locked uint u0) ;; Total STX locked as collateral

;; PUBLIC FUNCTIONS

;; Initialize a new user's credit profile in the system
;; Must be called before requesting any loans
(define-public (initialize-score)
  (let ((sender tx-sender))
    (asserts! (is-none (map-get? UserScores { user: sender })) ERR-UNAUTHORIZED)
    (ok (map-set UserScores { user: sender } {
      score: MIN-SCORE,
      total-borrowed: u0,
      total-repaid: u0,
      loans-taken: u0,
      loans-repaid: u0,
      last-update: stacks-block-height,
    }))
  )
)

;; Request a new loan with specified parameters
;; Returns unique loan ID upon successful creation
(define-public (request-loan
    (amount uint)
    (collateral uint)
    (duration uint)
  )
  (let (
      (sender tx-sender)
      (loan-id (+ (var-get next-loan-id) u1))
      (user-score (unwrap! (map-get? UserScores { user: sender }) ERR-UNAUTHORIZED))
      (active-loans (default-to { active-loans: (list) } (map-get? UserLoans { user: sender })))
    )
    ;; Validate loan request parameters
    (asserts! (>= (get score user-score) MIN-LOAN-SCORE) ERR-INSUFFICIENT-SCORE)
    (asserts! (<= (len (get active-loans active-loans)) u5) ERR-ACTIVE-LOAN)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (and (> duration u0) (<= duration u52560)) ERR-INVALID-DURATION)

    ;; Calculate collateral requirements based on credit score
    (let ((required-collateral (calculate-required-collateral amount (get score user-score))))
      (asserts! (>= collateral required-collateral) ERR-INSUFFICIENT-BALANCE)

      ;; Secure collateral transfer
      (try! (stx-transfer? collateral sender (as-contract tx-sender)))

      ;; Create new loan record
      (map-set Loans { loan-id: loan-id } {
        borrower: sender,
        amount: amount,
        collateral: collateral,
        due-height: (+ stacks-block-height duration),
        interest-rate: (calculate-interest-rate (get score user-score)),
        is-active: true,
        is-defaulted: false,
        repaid-amount: u0,
      })

      ;; Update user's active loan list
      (try! (update-user-loans sender loan-id))

      ;; Transfer approved loan amount to borrower
      (as-contract (try! (stx-transfer? amount tx-sender sender)))

      ;; Update system counters
      (var-set next-loan-id loan-id)
      (var-set total-stx-locked (+ (var-get total-stx-locked) collateral))
      (ok loan-id)
    )
  )
)

;; Process loan repayment (supports partial and full payments)
;; Returns collateral when loan is completely repaid
(define-public (repay-loan
    (loan-id uint)
    (amount uint)
  )
  (let (
      (sender tx-sender)
      (loan (unwrap! (map-get? Loans { loan-id: loan-id }) ERR-LOAN-NOT-FOUND))
    )
    ;; Validate repayment authorization
    (asserts! (is-eq sender (get borrower loan)) ERR-UNAUTHORIZED)
    (asserts! (get is-active loan) ERR-LOAN-NOT-FOUND)
    (asserts! (not (get is-defaulted loan)) ERR-LOAN-DEFAULTED)
    (asserts! (<= loan-id (var-get next-loan-id)) ERR-INVALID-LOAN-ID)

    ;; Calculate outstanding balance
    (let ((total-due (calculate-total-due loan)))
      (asserts! (>= amount u0) ERR-INVALID-AMOUNT)

      ;; Process repayment transfer
      (try! (stx-transfer? amount sender (as-contract tx-sender)))

      ;; Update loan repayment status
      (let ((new-repaid-amount (+ (get repaid-amount loan) amount)))
        (map-set Loans { loan-id: loan-id }
          (merge loan {
            repaid-amount: new-repaid-amount,
            is-active: (< new-repaid-amount total-due),
          })
        )

        ;; Handle complete loan repayment
        (if (>= new-repaid-amount total-due)
          (begin
            (try! (update-credit-score sender true loan))
            (as-contract (try! (stx-transfer? (get collateral loan) tx-sender sender)))
            (var-set total-stx-locked
              (- (var-get total-stx-locked) (get collateral loan))
            )
          )
          true
        )
        (ok true)
      )
    )
  )
)

;; PRIVATE HELPER FUNCTIONS

;; Calculate required collateral based on borrower's credit score
;; Higher credit scores enable lower collateral requirements
(define-private (calculate-required-collateral
    (amount uint)
    (score uint)
  )
  (let ((collateral-ratio (- u100 (/ (* score u50) u100))))
    (/ (* amount collateral-ratio) u100)
  )
)

;; Determine interest rate based on borrower's creditworthiness
;; Superior credit scores unlock preferential interest rates
(define-private (calculate-interest-rate (score uint))
  (let ((base-rate u10))
    (- base-rate (/ (* score u5) u100))
  )
)

;; Calculate total repayment amount including accrued interest
(define-private (calculate-total-due (loan {
  borrower: principal,
  amount: uint,
  collateral: uint,
  due-height: uint,
  interest-rate: uint,
  is-active: bool,
  is-defaulted: bool,
  repaid-amount: uint,
}))
  (let ((interest (* (get amount loan) (get interest-rate loan))))
    (+ (get amount loan) (/ interest u100))
  )
)

;; Dynamically adjust user credit score based on repayment behavior
;; Successful repayments boost score, defaults penalize creditworthiness
(define-private (update-credit-score
    (user principal)
    (success bool)
    (loan {
      borrower: principal,
      amount: uint,
      collateral: uint,
      due-height: uint,
      interest-rate: uint,
      is-active: bool,
      is-defaulted: bool,
      repaid-amount: uint,
    })
  )
  (let (
      (current-score (unwrap! (map-get? UserScores { user: user }) ERR-UNAUTHORIZED))
      (new-score (if success
        (if (<= (+ (get score current-score) u2) MAX-SCORE)
          (+ (get score current-score) u2)
          MAX-SCORE
        )
        (if (>= (- (get score current-score) u10) MIN-SCORE)
          (- (get score current-score) u10)
          MIN-SCORE
        )
      ))
    )
    (if success
      (map-set UserScores { user: user }
        (merge current-score {
          score: new-score,
          total-repaid: (+ (get total-repaid current-score) (get amount loan)),
          loans-repaid: (+ (get loans-repaid current-score) u1),
          last-update: stacks-block-height,
        })
      )
      (map-set UserScores { user: user }
        (merge current-score {
          score: new-score,
          last-update: stacks-block-height,
        })
      )
    )
    (ok true)
  )
)

;; Maintain user's active loan registry for efficient tracking
(define-private (update-user-loans
    (user principal)
    (loan-id uint)
  )
  (let ((user-loans (default-to { active-loans: (list) } (map-get? UserLoans { user: user }))))
    (map-set UserLoans { user: user } { active-loans: (unwrap! (as-max-len? (append (get active-loans user-loans) loan-id) u20)
      ERR-ACTIVE-LOAN
    ) }
    )
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; Retrieve comprehensive user credit profile and lending history
(define-read-only (get-user-score (user principal))
  (map-get? UserScores { user: user })
)

;; Fetch detailed information for specific loan
(define-read-only (get-loan (loan-id uint))
  (map-get? Loans { loan-id: loan-id })
)

;; Get user's current active loan portfolio
(define-read-only (get-user-active-loans (user principal))
  (map-get? UserLoans { user: user })
)

;; ADMINISTRATIVE FUNCTIONS

;; Mark overdue loan as defaulted (Contract Owner Only)
;; Triggers credit score penalty and loan closure
(define-public (mark-loan-defaulted (loan-id uint))
  (let ((loan (unwrap! (map-get? Loans { loan-id: loan-id }) ERR-LOAN-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (>= stacks-block-height (get due-height loan)) ERR-NOT-DUE)
    (asserts! (get is-active loan) ERR-LOAN-NOT-FOUND)
    (asserts! (<= loan-id (var-get next-loan-id)) ERR-INVALID-LOAN-ID)

    ;; Update loan default status
    (map-set Loans { loan-id: loan-id }
      (merge loan {
        is-defaulted: true,
        is-active: false,
      })
    )

    ;; Apply credit score penalty for default
    (try! (update-credit-score (get borrower loan) false loan))
    (ok true)
  )
)
