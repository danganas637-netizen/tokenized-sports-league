;; Tokenized Inter-School Sports Leagues
;; A reputation-based system for tracking athletic achievements across educational institutions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-school-admin (err u105))
(define-constant err-team-full (err u106))
(define-constant err-already-member (err u107))
(define-constant err-invalid-score (err u108))
(define-constant err-same-team (err u109))

;; Data Variables
(define-data-var school-id-nonce uint u0)
(define-data-var player-id-nonce uint u0)
(define-data-var team-id-nonce uint u0)
(define-data-var match-id-nonce uint u0)
(define-data-var current-season uint u1)
(define-data-var max-team-size uint u15)
(define-data-var base-win-reputation uint u100)
(define-data-var base-loss-reputation uint u10)

;; Data Maps

;; School registry
(define-map schools
  uint
  {
    name: (string-ascii 100),
    admin: principal,
    verified: bool,
    registration-block: uint,
    total-teams: uint
  }
)

;; School admin lookup
(define-map school-admins principal uint)

;; Player profiles
(define-map players
  uint
  {
    name: (string-ascii 50),
    school-id: uint,
    reputation: uint,
    matches-played: uint,
    wins: uint,
    losses: uint,
    active: bool,
    registration-block: uint
  }
)

;; Player principal to ID mapping
(define-map player-principals principal uint)

;; Team registry
(define-map teams
  uint
  {
    name: (string-ascii 50),
    school-id: uint,
    sport: (string-ascii 30),
    captain: uint,
    reputation: uint,
    wins: uint,
    losses: uint,
    draws: uint,
    active: bool,
    creation-block: uint,
    season: uint
  }
)

;; Team rosters
(define-map team-rosters
  { team-id: uint, player-id: uint }
  {
    position: (string-ascii 20),
    joined-block: uint,
    matches-played: uint
  }
)

;; Team member count
(define-map team-member-count uint uint)

;; Match records
(define-map matches
  uint
  {
    team-a: uint,
    team-b: uint,
    score-a: uint,
    score-b: uint,
    sport: (string-ascii 30),
    match-block: uint,
    season: uint,
    verified: bool,
    recorder: principal
  }
)

;; Player season stats
(define-map player-season-stats
  { player-id: uint, season: uint }
  {
    reputation-earned: uint,
    matches: uint,
    wins: uint,
    losses: uint
  }
)

;; School lookup by name (for uniqueness)
(define-map school-names (string-ascii 100) bool)

;; Read-Only Functions

(define-read-only (get-school (school-id uint))
  (map-get? schools school-id)
)

(define-read-only (get-school-by-admin (admin principal))
  (match (map-get? school-admins admin)
    school-id (map-get? schools school-id)
    none
  )
)

(define-read-only (get-player (player-id uint))
  (map-get? players player-id)
)

(define-read-only (get-player-by-principal (player-principal principal))
  (match (map-get? player-principals player-principal)
    player-id (map-get? players player-id)
    none
  )
)

(define-read-only (get-team (team-id uint))
  (map-get? teams team-id)
)

(define-read-only (get-team-roster (team-id uint) (player-id uint))
  (map-get? team-rosters { team-id: team-id, player-id: player-id })
)

(define-read-only (get-team-size (team-id uint))
  (default-to u0 (map-get? team-member-count team-id))
)

(define-read-only (get-match (match-id uint))
  (map-get? matches match-id)
)

(define-read-only (get-player-season-stats (player-id uint) (season uint))
  (map-get? player-season-stats { player-id: player-id, season: season })
)

(define-read-only (get-current-season)
  (ok (var-get current-season))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

(define-read-only (get-school-count)
  (ok (var-get school-id-nonce))
)

(define-read-only (get-player-count)
  (ok (var-get player-id-nonce))
)

(define-read-only (get-team-count)
  (ok (var-get team-id-nonce))
)

(define-read-only (get-match-count)
  (ok (var-get match-id-nonce))
)

;; Public Functions

;; Register a new school
(define-public (register-school (name (string-ascii 100)))
  (let
    (
      (new-id (+ (var-get school-id-nonce) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (is-none (map-get? school-names name)) err-already-exists)
    (asserts! (is-none (map-get? school-admins tx-sender)) err-already-exists)
    
    (map-set schools new-id {
      name: name,
      admin: tx-sender,
      verified: false,
      registration-block: stacks-block-height,
      total-teams: u0
    })
    (map-set school-admins tx-sender new-id)
    (map-set school-names name true)
    (var-set school-id-nonce new-id)
    (ok new-id)
  )
)

;; Verify a school (owner only)
(define-public (verify-school (school-id uint))
  (let
    (
      (school (unwrap! (map-get? schools school-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set schools school-id (merge school { verified: true }))
    (ok true)
  )
)

;; Register a player
(define-public (register-player (name (string-ascii 50)) (school-id uint))
  (let
    (
      (new-id (+ (var-get player-id-nonce) u1))
      (school (unwrap! (map-get? schools school-id) err-not-found))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (is-none (map-get? player-principals tx-sender)) err-already-exists)
    
    (map-set players new-id {
      name: name,
      school-id: school-id,
      reputation: u0,
      matches-played: u0,
      wins: u0,
      losses: u0,
      active: true,
      registration-block: stacks-block-height
    })
    (map-set player-principals tx-sender new-id)
    (var-set player-id-nonce new-id)
    (ok new-id)
  )
)

;; Create a team
(define-public (create-team (name (string-ascii 50)) (sport (string-ascii 30)) (captain-id uint))
  (let
    (
      (new-id (+ (var-get team-id-nonce) u1))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
      (school (unwrap! (map-get? schools school-id) err-not-found))
      (captain (unwrap! (map-get? players captain-id) err-not-found))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len sport) u0) err-invalid-input)
    (asserts! (is-eq (get school-id captain) school-id) err-unauthorized)
    (asserts! (get active captain) err-invalid-input)
    
    (map-set teams new-id {
      name: name,
      school-id: school-id,
      sport: sport,
      captain: captain-id,
      reputation: u0,
      wins: u0,
      losses: u0,
      draws: u0,
      active: true,
      creation-block: stacks-block-height,
      season: (var-get current-season)
    })
    (map-set team-member-count new-id u0)
    (map-set schools school-id (merge school { total-teams: (+ (get total-teams school) u1) }))
    (var-set team-id-nonce new-id)
    (ok new-id)
  )
)

;; Add player to team
(define-public (add-team-member (team-id uint) (player-id uint) (position (string-ascii 20)))
  (let
    (
      (team (unwrap! (map-get? teams team-id) err-not-found))
      (player (unwrap! (map-get? players player-id) err-not-found))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
      (current-size (get-team-size team-id))
    )
    (asserts! (is-eq (get school-id team) school-id) err-unauthorized)
    (asserts! (is-eq (get school-id player) school-id) err-unauthorized)
    (asserts! (get active player) err-invalid-input)
    (asserts! (get active team) err-invalid-input)
    (asserts! (< current-size (var-get max-team-size)) err-team-full)
    (asserts! (is-none (map-get? team-rosters { team-id: team-id, player-id: player-id })) err-already-member)
    
    (map-set team-rosters { team-id: team-id, player-id: player-id } {
      position: position,
      joined-block: stacks-block-height,
      matches-played: u0
    })
    (map-set team-member-count team-id (+ current-size u1))
    (ok true)
  )
)

;; Record a match result
(define-public (record-match (team-a-id uint) (team-b-id uint) (score-a uint) (score-b uint))
  (let
    (
      (new-match-id (+ (var-get match-id-nonce) u1))
      (team-a (unwrap! (map-get? teams team-a-id) err-not-found))
      (team-b (unwrap! (map-get? teams team-b-id) err-not-found))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
      (current-season-val (var-get current-season))
    )
    (asserts! (not (is-eq team-a-id team-b-id)) err-same-team)
    (asserts! (is-eq (get sport team-a) (get sport team-b)) err-invalid-input)
    (asserts! (or (is-eq (get school-id team-a) school-id) (is-eq (get school-id team-b) school-id)) err-unauthorized)
    (asserts! (get active team-a) err-invalid-input)
    (asserts! (get active team-b) err-invalid-input)
    
    ;; Record match
    (map-set matches new-match-id {
      team-a: team-a-id,
      team-b: team-b-id,
      score-a: score-a,
      score-b: score-b,
      sport: (get sport team-a),
      match-block: stacks-block-height,
      season: current-season-val,
      verified: true,
      recorder: tx-sender
    })
    
    ;; Update team records
    (if (> score-a score-b)
      (begin
        (map-set teams team-a-id (merge team-a { 
          wins: (+ (get wins team-a) u1),
          reputation: (+ (get reputation team-a) (var-get base-win-reputation))
        }))
        (map-set teams team-b-id (merge team-b { 
          losses: (+ (get losses team-b) u1),
          reputation: (+ (get reputation team-b) (var-get base-loss-reputation))
        }))
      )
      (if (< score-a score-b)
        (begin
          (map-set teams team-a-id (merge team-a { 
            losses: (+ (get losses team-a) u1),
            reputation: (+ (get reputation team-a) (var-get base-loss-reputation))
          }))
          (map-set teams team-b-id (merge team-b { 
            wins: (+ (get wins team-b) u1),
            reputation: (+ (get reputation team-b) (var-get base-win-reputation))
          }))
        )
        (begin
          (map-set teams team-a-id (merge team-a { 
            draws: (+ (get draws team-a) u1),
            reputation: (+ (get reputation team-a) (/ (var-get base-win-reputation) u2))
          }))
          (map-set teams team-b-id (merge team-b { 
            draws: (+ (get draws team-b) u1),
            reputation: (+ (get reputation team-b) (/ (var-get base-win-reputation) u2))
          }))
        )
      )
    )
    
    (var-set match-id-nonce new-match-id)
    (ok new-match-id)
  )
)

;; Award reputation to a player
(define-public (award-player-reputation (player-id uint) (amount uint) (is-win bool))
  (let
    (
      (player (unwrap! (map-get? players player-id) err-not-found))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
      (current-season-val (var-get current-season))
    )
    (asserts! (is-eq (get school-id player) school-id) err-unauthorized)
    (asserts! (get active player) err-invalid-input)
    
    ;; Update player stats
    (map-set players player-id (merge player {
      reputation: (+ (get reputation player) amount),
      matches-played: (+ (get matches-played player) u1),
      wins: (if is-win (+ (get wins player) u1) (get wins player)),
      losses: (if is-win (get losses player) (+ (get losses player) u1))
    }))
    
    ;; Update season stats
    (match (map-get? player-season-stats { player-id: player-id, season: current-season-val })
      existing-stats
        (map-set player-season-stats { player-id: player-id, season: current-season-val } {
          reputation-earned: (+ (get reputation-earned existing-stats) amount),
          matches: (+ (get matches existing-stats) u1),
          wins: (if is-win (+ (get wins existing-stats) u1) (get wins existing-stats)),
          losses: (if is-win (get losses existing-stats) (+ (get losses existing-stats) u1))
        })
      (map-set player-season-stats { player-id: player-id, season: current-season-val } {
        reputation-earned: amount,
        matches: u1,
        wins: (if is-win u1 u0),
        losses: (if is-win u0 u1)
      })
    )
    
    (ok true)
  )
)

;; Deactivate a player
(define-public (deactivate-player (player-id uint))
  (let
    (
      (player (unwrap! (map-get? players player-id) err-not-found))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
    )
    (asserts! (is-eq (get school-id player) school-id) err-unauthorized)
    
    (map-set players player-id (merge player { active: false }))
    (ok true)
  )
)

;; Deactivate a team
(define-public (deactivate-team (team-id uint))
  (let
    (
      (team (unwrap! (map-get? teams team-id) err-not-found))
      (school-id (unwrap! (map-get? school-admins tx-sender) err-not-school-admin))
    )
    (asserts! (is-eq (get school-id team) school-id) err-unauthorized)
    
    (map-set teams team-id (merge team { active: false }))
    (ok true)
  )
)

;; Advance season (owner only)
(define-public (advance-season)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set current-season (+ (var-get current-season) u1))
    (ok (var-get current-season))
  )
)

;; Update base reputation values (owner only)
(define-public (update-reputation-values (win-amount uint) (loss-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> win-amount u0) err-invalid-input)
    (asserts! (> loss-amount u0) err-invalid-input)
    
    (var-set base-win-reputation win-amount)
    (var-set base-loss-reputation loss-amount)
    (ok true)
  )
)

;; Update max team size (owner only)
(define-public (update-max-team-size (new-size uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-size u0) err-invalid-input)
    
    (var-set max-team-size new-size)
    (ok new-size)
  )
)

;; title: sports-league
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

