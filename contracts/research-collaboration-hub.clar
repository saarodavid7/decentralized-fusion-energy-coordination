;; title: research-collaboration-hub
;; version: 1.0.0
;; summary: Enable fusion research collaboration and data sharing
;; description: Coordinate international research efforts, manage intellectual property, track breakthrough discoveries, and accelerate fusion development

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-RESEARCH-NOT-FOUND (err u201))
(define-constant ERR-INVALID-PARAMETERS (err u202))
(define-constant ERR-COLLABORATION-NOT-FOUND (err u203))
(define-constant ERR-DISCOVERY-NOT-FOUND (err u204))
(define-constant ERR-IP-ALREADY-REGISTERED (err u205))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u206))

;; Research status constants
(define-constant STATUS-PROPOSED u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-SUSPENDED u3)
(define-constant STATUS-BREAKTHROUGH u4)

;; IP status constants
(define-constant IP-STATUS-PENDING u0)
(define-constant IP-STATUS-APPROVED u1)
(define-constant IP-STATUS-PUBLIC-DOMAIN u2)
(define-constant IP-STATUS-LICENSED u3)

;; Discovery types
(define-constant DISCOVERY-THEORETICAL u0)
(define-constant DISCOVERY-EXPERIMENTAL u1)
(define-constant DISCOVERY-BREAKTHROUGH u2)
(define-constant DISCOVERY-MILESTONE u3)

;; data vars
(define-data-var total-research-projects uint u0)
(define-data-var total-collaborations uint u0)
(define-data-var total-discoveries uint u0)
(define-data-var total-ip-registrations uint u0)
(define-data-var global-research-fund uint u0)

;; data maps
(define-map research-projects
  { project-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    lead-researcher: principal,
    collaborators: (list 20 principal),
    status: uint,
    funding-required: uint,
    funding-received: uint,
    start-block: uint,
    end-block: uint,
    research-area: (string-ascii 50),
    priority-level: uint
  }
)

(define-map researcher-profiles
  { researcher: principal }
  {
    name: (string-ascii 50),
    institution: (string-ascii 100),
    specialization: (string-ascii 50),
    reputation-score: uint,
    projects-led: uint,
    projects-collaborated: uint,
    discoveries-made: uint,
    h-index: uint
  }
)

(define-map collaborations
  { collaboration-id: uint }
  {
    project-id: uint,
    participants: (list 10 principal),
    data-shared: bool,
    equipment-shared: bool,
    funding-shared: bool,
    agreement-hash: (buff 32),
    start-date: uint,
    status: uint
  }
)

(define-map research-data
  { data-id: uint }
  {
    project-id: uint,
    researcher: principal,
    data-type: (string-ascii 50),
    data-hash: (buff 32),
    access-level: uint,
    verification-count: uint,
    peer-reviewed: bool,
    publication-date: uint
  }
)

(define-map discoveries
  { discovery-id: uint }
  {
    project-id: uint,
    discoverer: principal,
    title: (string-ascii 100),
    description: (string-ascii 300),
    discovery-type: uint,
    impact-score: uint,
    verification-status: bool,
    publication-block: uint,
    patent-pending: bool
  }
)

(define-map intellectual-property
  { ip-id: uint }
  {
    discovery-id: uint,
    owner: principal,
    patent-title: (string-ascii 100),
    patent-description: (string-ascii 500),
    filing-date: uint,
    status: uint,
    licensing-terms: (string-ascii 200),
    royalty-rate: uint,
    public-benefit-score: uint
  }
)

(define-map funding-allocations
  { allocation-id: uint }
  {
    project-id: uint,
    funder: principal,
    amount: uint,
    allocation-date: uint,
    milestone-requirements: (list 5 (string-ascii 100)),
    disbursement-schedule: (list 5 uint)
  }
)

;; public functions

;; Register a new research project
(define-public (register-research-project 
    (title (string-ascii 100)) 
    (description (string-ascii 500))
    (research-area (string-ascii 50))
    (funding-required uint)
    (duration uint)
    (priority-level uint))
  (let (
    (project-id (+ (var-get total-research-projects) u1))
  )
    (map-set research-projects
      { project-id: project-id }
      {
        title: title,
        description: description,
        lead-researcher: tx-sender,
        collaborators: (list),
        status: STATUS-PROPOSED,
        funding-required: funding-required,
        funding-received: u0,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration),
        research-area: research-area,
        priority-level: priority-level
      }
    )
    (var-set total-research-projects project-id)
    (ok project-id)
  )
)

;; Join research collaboration
(define-public (join-collaboration (project-id uint))
  (let (
    (project (unwrap! (map-get? research-projects { project-id: project-id }) ERR-RESEARCH-NOT-FOUND))
    (current-collaborators (get collaborators project))
  )
    (asserts! (< (len current-collaborators) u20) ERR-INVALID-PARAMETERS)
    
    (map-set research-projects
      { project-id: project-id }
      (merge project { collaborators: (unwrap! (as-max-len? (append current-collaborators tx-sender) u20) ERR-INVALID-PARAMETERS) })
    )
    
    ;; Update researcher profile
    (update-researcher-collaboration-count tx-sender)
    (ok true)
  )
)

;; Submit research data
(define-public (submit-research-data 
    (project-id uint) 
    (data-type (string-ascii 50))
    (data-hash (buff 32))
    (access-level uint))
  (let (
    (project (unwrap! (map-get? research-projects { project-id: project-id }) ERR-RESEARCH-NOT-FOUND))
    (data-id (+ (var-get total-research-projects) u1))
  )
    (asserts! (or 
      (is-eq (get lead-researcher project) tx-sender)
      (is-some (index-of (get collaborators project) tx-sender))
    ) ERR-UNAUTHORIZED)
    
    (map-set research-data
      { data-id: data-id }
      {
        project-id: project-id,
        researcher: tx-sender,
        data-type: data-type,
        data-hash: data-hash,
        access-level: access-level,
        verification-count: u0,
        peer-reviewed: false,
        publication-date: stacks-block-height
      }
    )
    (ok data-id)
  )
)

;; Register breakthrough discovery
(define-public (register-discovery 
    (project-id uint)
    (title (string-ascii 100))
    (description (string-ascii 300))
    (discovery-type uint)
    (patent-pending bool))
  (let (
    (project (unwrap! (map-get? research-projects { project-id: project-id }) ERR-RESEARCH-NOT-FOUND))
    (discovery-id (+ (var-get total-discoveries) u1))
    (impact-score (calculate-discovery-impact discovery-type))
  )
    (asserts! (or 
      (is-eq (get lead-researcher project) tx-sender)
      (is-some (index-of (get collaborators project) tx-sender))
    ) ERR-UNAUTHORIZED)
    
    (map-set discoveries
      { discovery-id: discovery-id }
      {
        project-id: project-id,
        discoverer: tx-sender,
        title: title,
        description: description,
        discovery-type: discovery-type,
        impact-score: impact-score,
        verification-status: false,
        publication-block: stacks-block-height,
        patent-pending: patent-pending
      }
    )
    
    ;; Update project status if breakthrough
    (if (is-eq discovery-type DISCOVERY-BREAKTHROUGH)
      (map-set research-projects
        { project-id: project-id }
        (merge project { status: STATUS-BREAKTHROUGH })
      )
      true
    )
    
    (var-set total-discoveries discovery-id)
    (update-researcher-discovery-count tx-sender)
    (ok discovery-id)
  )
)

;; Register intellectual property
(define-public (register-ip 
    (discovery-id uint)
    (patent-title (string-ascii 100))
    (patent-description (string-ascii 500))
    (licensing-terms (string-ascii 200))
    (royalty-rate uint)
    (public-benefit-score uint))
  (let (
    (discovery (unwrap! (map-get? discoveries { discovery-id: discovery-id }) ERR-DISCOVERY-NOT-FOUND))
    (ip-id (+ (var-get total-ip-registrations) u1))
  )
    (asserts! (is-eq (get discoverer discovery) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (get patent-pending discovery) ERR-INVALID-PARAMETERS)
    
    (map-set intellectual-property
      { ip-id: ip-id }
      {
        discovery-id: discovery-id,
        owner: tx-sender,
        patent-title: patent-title,
        patent-description: patent-description,
        filing-date: stacks-block-height,
        status: IP-STATUS-PENDING,
        licensing-terms: licensing-terms,
        royalty-rate: royalty-rate,
        public-benefit-score: public-benefit-score
      }
    )
    
    (var-set total-ip-registrations ip-id)
    (ok ip-id)
  )
)

;; Verify research data (peer review)
(define-public (verify-research-data (data-id uint))
  (let (
    (data (unwrap! (map-get? research-data { data-id: data-id }) ERR-RESEARCH-NOT-FOUND))
    (current-verifications (get verification-count data))
  )
    (asserts! (not (is-eq (get researcher data) tx-sender)) ERR-UNAUTHORIZED)
    
    (map-set research-data
      { data-id: data-id }
      (merge data { 
        verification-count: (+ current-verifications u1),
        peer-reviewed: (>= (+ current-verifications u1) u3)
      })
    )
    (ok true)
  )
)

;; Allocate funding to research project
(define-public (allocate-funding (project-id uint) (amount uint))
  (let (
    (project (unwrap! (map-get? research-projects { project-id: project-id }) ERR-RESEARCH-NOT-FOUND))
    (current-funding (get funding-received project))
    (allocation-id (+ (var-get total-collaborations) u1))
  )
    (map-set research-projects
      { project-id: project-id }
      (merge project { funding-received: (+ current-funding amount) })
    )
    
    (map-set funding-allocations
      { allocation-id: allocation-id }
      {
        project-id: project-id,
        funder: tx-sender,
        amount: amount,
        allocation-date: stacks-block-height,
        milestone-requirements: (list),
        disbursement-schedule: (list)
      }
    )
    
    (var-set global-research-fund (+ (var-get global-research-fund) amount))
    (ok allocation-id)
  )
)

;; read only functions

;; Get research project information
(define-read-only (get-research-project (project-id uint))
  (map-get? research-projects { project-id: project-id })
)

;; Get researcher profile
(define-read-only (get-researcher-profile (researcher principal))
  (map-get? researcher-profiles { researcher: researcher })
)

;; Get discovery information
(define-read-only (get-discovery-info (discovery-id uint))
  (map-get? discoveries { discovery-id: discovery-id })
)

;; Get IP information
(define-read-only (get-ip-info (ip-id uint))
  (map-get? intellectual-property { ip-id: ip-id })
)

;; Get research data
(define-read-only (get-research-data-info (data-id uint))
  (map-get? research-data { data-id: data-id })
)

;; Get global statistics
(define-read-only (get-global-research-stats)
  (ok {
    total-projects: (var-get total-research-projects),
    total-collaborations: (var-get total-collaborations),
    total-discoveries: (var-get total-discoveries),
    total-ip-registrations: (var-get total-ip-registrations),
    global-research-fund: (var-get global-research-fund)
  })
)

;; Check collaboration eligibility
(define-read-only (check-collaboration-eligibility (project-id uint) (researcher principal))
  (match (map-get? research-projects { project-id: project-id })
    project
      (let (
        (current-collaborators (get collaborators project))
        (is-lead (is-eq (get lead-researcher project) researcher))
        (already-collaborator (is-some (index-of current-collaborators researcher)))
      )
        (ok (and (not is-lead) (not already-collaborator) (< (len current-collaborators) u20)))
      )
    ERR-RESEARCH-NOT-FOUND
  )
)

;; private functions

;; Calculate discovery impact score
(define-private (calculate-discovery-impact (discovery-type uint))
  (if (is-eq discovery-type DISCOVERY-BREAKTHROUGH)
    u100
    (if (is-eq discovery-type DISCOVERY-MILESTONE)
      u75
      (if (is-eq discovery-type DISCOVERY-EXPERIMENTAL)
        u50
        u25
      )
    )
  )
)

;; Update researcher collaboration count
(define-private (update-researcher-collaboration-count (researcher principal))
  (match (map-get? researcher-profiles { researcher: researcher })
    profile
      (map-set researcher-profiles
        { researcher: researcher }
        (merge profile { projects-collaborated: (+ (get projects-collaborated profile) u1) })
      )
    ;; Create new profile if doesn't exist
    (map-set researcher-profiles
      { researcher: researcher }
      {
        name: "",
        institution: "",
        specialization: "",
        reputation-score: u50,
        projects-led: u0,
        projects-collaborated: u1,
        discoveries-made: u0,
        h-index: u0
      }
    )
  )
)

;; Update researcher discovery count
(define-private (update-researcher-discovery-count (researcher principal))
  (match (map-get? researcher-profiles { researcher: researcher })
    profile
      (map-set researcher-profiles
        { researcher: researcher }
        (merge profile { 
          discoveries-made: (+ (get discoveries-made profile) u1),
          reputation-score: (+ (get reputation-score profile) u10)
        })
      )
    ;; Create new profile if doesn't exist
    (map-set researcher-profiles
      { researcher: researcher }
      {
        name: "",
        institution: "",
        specialization: "",
        reputation-score: u60,
        projects-led: u0,
        projects-collaborated: u0,
        discoveries-made: u1,
        h-index: u0
      }
    )
  )
)

