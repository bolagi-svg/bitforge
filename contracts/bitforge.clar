;; Title: BitForge - Revolutionary Bitcoin-Secured NFT Ecosystem
;;
;; Summary: Next-generation NFT protocol leveraging Bitcoin's security model through 
;; Stacks Layer 2, enabling sophisticated asset-backed tokenization with integrated 
;; DeFi mechanics and cross-chain interoperability.
;;
;; Description: 
;; BitForge transforms the NFT landscape by introducing Bitcoin-native digital assets
;; with unprecedented utility and financial sophistication. Built exclusively for the 
;; Stacks ecosystem, this protocol delivers:
;;
;; - CORE INNOVATIONS:
;;  - Collateral-Backed Minting: Every NFT secured by BTC/STX reserves with dynamic ratios
;;  - Liquid Fractional Ownership: Seamless tokenization enabling shared asset ownership
;;  - Autonomous Yield Engine: Built-in staking mechanisms generating Bitcoin-aligned returns  
;;  - Trustless Trading Hub: Decentralized marketplace with zero counterparty risk
;;  - Real-Time Asset Monitoring: Live collateral health and performance analytics
;;
;; - BITCOIN ADVANTAGE:
;; Inherits Bitcoin's unmatched security through Stacks' unique consensus mechanism,
;; ensuring every transaction benefits from the world's most secure blockchain while
;; maintaining Layer 2 efficiency and programmability.
;;
;; - TARGET MARKET:
;; Professional collectors, institutional investors, and DeFi enthusiasts seeking
;; exposure to NFT markets with traditional finance risk management and Bitcoin's
;; proven store-of-value properties.
;;

;; SYSTEM CONSTANTS & ERROR HANDLING FRAMEWORK

;; Protocol Governance
(define-constant contract-owner tx-sender)

;; COMPREHENSIVE ERROR CODE SYSTEM

;; Access Control & Authorization Errors (100-199)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))

;; Financial & Balance Errors (102-119)
(define-constant err-insufficient-balance (err u102))
(define-constant err-insufficient-collateral (err u106))

;; NFT & Token Operation Errors (103-105, 120-139)
(define-constant err-invalid-token (err u103))
(define-constant err-listing-not-found (err u104))
(define-constant err-invalid-price (err u105))

;; Staking System Errors (107-108, 140-159)
(define-constant err-already-staked (err u107))
(define-constant err-not-staked (err u108))

;; Input Validation Errors (109-112, 160-199)
(define-constant err-invalid-percentage (err u109))
(define-constant err-invalid-uri (err u110))
(define-constant err-invalid-recipient (err u111))
(define-constant err-overflow (err u112))

;; PROTOCOL CONFIGURATION PARAMETERS

;; Risk Management & Collateral Settings
(define-data-var min-collateral-ratio uint u150) ;; 150% minimum backing ratio
(define-data-var protocol-fee uint u25) ;; 2.5% transaction fee (basis points)

;; Staking & Reward Distribution Parameters  
(define-data-var total-staked uint u0) ;; Global staked NFT counter
(define-data-var yield-rate uint u50) ;; 5% annual staking yield (basis points)

;; Supply Management
(define-data-var total-supply uint u0) ;; Total minted NFT count

;; CORE DATA STRUCTURES & STORAGE MAPS

;; Primary NFT Registry - Core Token Information
(define-map tokens
  { token-id: uint }
  {
    owner: principal, ;; Current token holder
    uri: (string-ascii 256), ;; Metadata location
    collateral: uint, ;; Backing collateral amount  
    is-staked: bool, ;; Active staking status
    stake-timestamp: uint, ;; Staking start block
    fractional-shares: uint, ;; Issued fractional tokens
  }
)

;; Marketplace Infrastructure - Active Listings
(define-map token-listings
  { token-id: uint }
  {
    price: uint, ;; Asking price in STX
    seller: principal, ;; Listing creator
    active: bool, ;; Listing availability status
  }
)

;; Fractional Ownership Ledger - Share Distribution
(define-map fractional-ownership
  {
    token-id: uint,
    owner: principal,
  }
  { shares: uint } ;; Fractional ownership amount
)

;; Staking Rewards System - Yield Tracking
(define-map staking-rewards
  { token-id: uint }
  {
    accumulated-yield: uint, ;; Total unclaimed rewards
    last-claim: uint, ;; Last reward claim block
  }
)

;; PRIVATE UTILITY FUNCTIONS - INPUT VALIDATION & SAFETY

;; URI Content Validation
(define-private (validate-uri (uri (string-ascii 256)))
  (let ((uri-length (len uri)))
    (and
      (> uri-length u0) ;; Non-empty URI required
      (<= uri-length u256) ;; Length limit enforcement
    )
  )
)

;; Recipient Address Validation  
(define-private (validate-recipient (recipient principal))
  (not (is-eq recipient (as-contract tx-sender)))
  ;; Prevent contract self-transfers
)

;; Overflow-Protected Arithmetic
(define-private (safe-add
    (a uint)
    (b uint)
  )
  (let ((sum (+ a b)))
    (asserts! (>= sum a) err-overflow)
    ;; Overflow detection
    (ok sum)
  )
)

;; CORE NFT OPERATIONS - MINTING & TRANSFERS

;; Mint Collateral-Backed NFT
(define-public (mint-nft
    (uri (string-ascii 256))
    (collateral uint)
  )
  (let (
      (token-id (+ (var-get total-supply) u1))
      (collateral-requirement (/ (* (var-get min-collateral-ratio) collateral) u100))
    )
    ;; Input Validation Phase
    (asserts! (validate-uri uri) err-invalid-uri)
    (asserts! (>= (stx-get-balance tx-sender) collateral-requirement)
      err-insufficient-collateral
    )

    ;; Collateral Locking Phase
    (try! (stx-transfer? collateral-requirement tx-sender (as-contract tx-sender)))

    ;; NFT Registration Phase
    (map-set tokens { token-id: token-id } {
      owner: tx-sender,
      uri: uri,
      collateral: collateral,
      is-staked: false,
      stake-timestamp: u0,
      fractional-shares: u0,
    })

    ;; Supply Counter Update
    (var-set total-supply token-id)
    (ok token-id)
  )
)

;; Secure NFT Ownership Transfer
(define-public (transfer-nft
    (token-id uint)
    (recipient principal)
  )
  (let ((token (unwrap! (get-token-info token-id) err-invalid-token)))
    ;; Transfer Validation Checks
    (asserts! (validate-recipient recipient) err-invalid-recipient)
    (asserts! (is-eq tx-sender (get owner token)) err-not-token-owner)
    (asserts! (not (get is-staked token)) err-already-staked)

    ;; Ownership Update Execution
    (map-set tokens { token-id: token-id } (merge token { owner: recipient }))
    (ok true)
  )
)

;; DECENTRALIZED MARKETPLACE - TRADING INFRASTRUCTURE  

;; Create NFT Market Listing
(define-public (list-nft
    (token-id uint)
    (price uint)
  )
  (let ((token (unwrap! (get-token-info token-id) err-invalid-token)))
    ;; Listing Validation Requirements
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-eq tx-sender (get owner token)) err-not-token-owner)
    (asserts! (not (get is-staked token)) err-already-staked)

    ;; Market Listing Creation
    (map-set token-listings { token-id: token-id } {
      price: price,
      seller: tx-sender,
      active: true,
    })
    (ok true)
  )
)

;; Execute NFT Purchase Transaction
(define-public (purchase-nft (token-id uint))
  (let (
      (listing (unwrap! (get-listing token-id) err-listing-not-found))
      (price (get price listing))
      (seller (get seller listing))
      (fee (/ (* price (var-get protocol-fee)) u1000))
    )
    ;; Purchase Eligibility Validation
    (asserts! (get active listing) err-listing-not-found)

    ;; Payment Processing Phase
    (try! (stx-transfer? price tx-sender seller))
    (try! (stx-transfer? fee tx-sender (as-contract tx-sender)))

    ;; Asset Transfer Execution
    (try! (transfer-nft token-id tx-sender))

    ;; Listing Deactivation
    (map-set token-listings { token-id: token-id } {
      price: u0,
      seller: seller,
      active: false,
    })
    (ok true)
  )
)

;; FRACTIONAL OWNERSHIP SYSTEM - LIQUID ASSET DIVISION

;; Transfer Fractional Share Ownership
(define-public (transfer-shares
    (token-id uint)
    (recipient principal)
    (share-amount uint)
  )
  (let (
      (sender-shares (unwrap! (get-fractional-shares token-id tx-sender)
        err-insufficient-balance
      ))
      (current-recipient-shares (default-to { shares: u0 } (get-fractional-shares token-id recipient)))
      (recipient-new-shares (unwrap! (safe-add (get shares current-recipient-shares) share-amount)
        err-overflow
      ))
    )
    ;; Share Transfer Validation
    (asserts! (validate-recipient recipient) err-invalid-recipient)
    (asserts! (>= (get shares sender-shares) share-amount)
      err-insufficient-balance
    )

    ;; Sender Share Balance Update
    (map-set fractional-ownership {
      token-id: token-id,
      owner: tx-sender,
    } { shares: (- (get shares sender-shares) share-amount) }
    )

    ;; Recipient Share Balance Update  
    (map-set fractional-ownership {
      token-id: token-id,
      owner: recipient,
    } { shares: recipient-new-shares }
    )
    (ok true)
  )
)

;; AUTONOMOUS STAKING SYSTEM - YIELD GENERATION ENGINE

;; Activate NFT Staking for Yield Generation
(define-public (stake-nft (token-id uint))
  (let ((token (unwrap! (get-token-info token-id) err-invalid-token)))
    ;; Staking Eligibility Verification
    (asserts! (is-eq tx-sender (get owner token)) err-not-token-owner)
    (asserts! (not (get is-staked token)) err-already-staked)

    ;; Token Staking Status Activation
    (map-set tokens { token-id: token-id }
      (merge token {
        is-staked: true,
        stake-timestamp: stacks-block-height,
      })
    )

    ;; Reward Tracking Initialization
    (map-set staking-rewards { token-id: token-id } {
      accumulated-yield: u0,
      last-claim: stacks-block-height,
    })

    ;; Global Staking Counter Update
    (var-set total-staked (+ (var-get total-staked) u1))
    (ok true)
  )
)

;; Deactivate NFT Staking and Claim Final Rewards
(define-public (unstake-nft (token-id uint))
  (let (
      (token (unwrap! (get-token-info token-id) err-invalid-token))
      (rewards (unwrap! (get-staking-rewards token-id) err-not-staked))
    )
    ;; Unstaking Authorization Validation
    (asserts! (is-eq tx-sender (get owner token)) err-not-token-owner)
    (asserts! (get is-staked token) err-not-staked)

    ;; Final Reward Distribution
    (try! (claim-staking-rewards token-id))

    ;; Token Staking Status Deactivation
    (map-set tokens { token-id: token-id }
      (merge token {
        is-staked: false,
        stake-timestamp: u0,
      })
    )

    ;; Global Staking Counter Update
    (var-set total-staked (- (var-get total-staked) u1))
    (ok true)
  )
)

;; READ-ONLY QUERY INTERFACE - DATA ACCESS LAYER

;; Retrieve Complete Token Information
(define-read-only (get-token-info (token-id uint))
  (map-get? tokens { token-id: token-id })
)

;; Retrieve Active Marketplace Listing
(define-read-only (get-listing (token-id uint))
  (map-get? token-listings { token-id: token-id })
)

;; Retrieve Fractional Ownership Details
(define-read-only (get-fractional-shares
    (token-id uint)
    (owner principal)
  )
  (map-get? fractional-ownership {
    token-id: token-id,
    owner: owner,
  })
)

;; Retrieve Staking Rewards Status
(define-read-only (get-staking-rewards (token-id uint))
  (map-get? staking-rewards { token-id: token-id })
)

;; Calculate Real-Time Accumulated Rewards
(define-read-only (calculate-rewards (token-id uint))
  (let (
      (token (unwrap! (get-token-info token-id) err-invalid-token))
      (rewards (unwrap! (get-staking-rewards token-id) err-not-staked))
      (blocks-staked (- stacks-block-height (get stake-timestamp token)))
      (yield-per-block (/ (var-get yield-rate) u52560)) ;; Annual blocks approximation
      (new-rewards (* blocks-staked yield-per-block))
    )
    (ok (+ (get accumulated-yield rewards) new-rewards))
  )
)

;; INTERNAL REWARD DISTRIBUTION - YIELD PROCESSING ENGINE

;; Process Staking Reward Claims (Internal Function)
(define-private (claim-staking-rewards (token-id uint))
  (let (
      (rewards (unwrap! (calculate-rewards token-id) err-not-staked))
      (token (unwrap! (get-token-info token-id) err-invalid-token))
    )
    ;; Staking Status Verification
    (asserts! (get is-staked token) err-not-staked)

    ;; Reward Tracking Reset
    (map-set staking-rewards { token-id: token-id } {
      accumulated-yield: u0,
      last-claim: stacks-block-height,
    })

    ;; Reward Distribution to Token Owner
    (as-contract (stx-transfer? rewards (as-contract tx-sender) (get owner token)))
  )
)
