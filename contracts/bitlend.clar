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