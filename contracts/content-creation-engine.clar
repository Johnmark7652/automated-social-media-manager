;; Content Creation Engine Smart Contract
;; Manages social media content creation, scheduling, brand voice, and multi-platform optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-platform (err u105))
(define-constant err-schedule-conflict (err u106))

;; Platform types
(define-constant platform-instagram u1)
(define-constant platform-tiktok u2)
(define-constant platform-twitter u3)
(define-constant platform-linkedin u4)
(define-constant platform-facebook u5)

;; Content status
(define-constant status-draft u0)
(define-constant status-scheduled u1)
(define-constant status-published u2)
(define-constant status-archived u3)

;; Data Variables
(define-data-var content-counter uint u0)
(define-data-var brand-voice-counter uint u0)
(define-data-var schedule-counter uint u0)
(define-data-var hashtag-counter uint u0)

;; Data Maps

;; Store brand voice profiles
(define-map brand-voices
  { brand-id: uint }
  {
    owner: principal,
    name: (string-ascii 50),
    tone: (string-ascii 30),
    keywords: (list 10 (string-ascii 30)),
    target-audience: (string-ascii 100),
    active: bool
  }
)

;; Store content items
(define-map content-items
  { content-id: uint }
  {
    creator: principal,
    brand-id: uint,
    title: (string-ascii 100),
    body: (string-utf8 500),
    platform: uint,
    status: uint,
    created-at: uint,
    scheduled-time: uint,
    engagement-score: uint
  }
)

;; Store hashtag suggestions
(define-map hashtag-library
  { hashtag-id: uint }
  {
    tag: (string-ascii 50),
    category: (string-ascii 30),
    popularity-score: uint,
    platform: uint,
    times-used: uint
  }
)

;; Store content schedules
(define-map content-schedule
  { schedule-id: uint }
  {
    content-id: uint,
    platform: uint,
    scheduled-time: uint,
    optimal-time: bool,
    timezone: (string-ascii 10),
    recurring: bool
  }
)

;; Platform-specific content optimizations
(define-map platform-optimization
  { platform: uint }
  {
    max-length: uint,
    optimal-hashtags: uint,
    best-post-times: (list 3 uint),
    engagement-multiplier: uint
  }
)

;; User permissions
(define-map content-permissions
  { user: principal, brand-id: uint }
  { can-create: bool, can-schedule: bool, can-publish: bool }
)

;; Read-only functions

(define-read-only (get-content (content-id uint))
  (map-get? content-items { content-id: content-id })
)

(define-read-only (get-brand-voice (brand-id uint))
  (map-get? brand-voices { brand-id: brand-id })
)

(define-read-only (get-hashtag (hashtag-id uint))
  (map-get? hashtag-library { hashtag-id: hashtag-id })
)

(define-read-only (get-schedule (schedule-id uint))
  (map-get? content-schedule { schedule-id: schedule-id })
)

(define-read-only (get-platform-optimization (platform uint))
  (map-get? platform-optimization { platform: platform })
)

(define-read-only (get-content-counter)
  (ok (var-get content-counter))
)

(define-read-only (get-user-permissions (user principal) (brand-id uint))
  (map-get? content-permissions { user: user, brand-id: brand-id })
)

(define-read-only (is-valid-platform (platform uint))
  (or
    (is-eq platform platform-instagram)
    (or
      (is-eq platform platform-tiktok)
      (or
        (is-eq platform platform-twitter)
        (or
          (is-eq platform platform-linkedin)
          (is-eq platform platform-facebook)
        )
      )
    )
  )
)

;; Public functions

;; Create a new brand voice profile
(define-public (create-brand-voice
  (name (string-ascii 50))
  (tone (string-ascii 30))
  (keywords (list 10 (string-ascii 30)))
  (target-audience (string-ascii 100))
  )
  (let
    (
      (new-brand-id (+ (var-get brand-voice-counter) u1))
    )
    (map-set brand-voices
      { brand-id: new-brand-id }
      {
        owner: tx-sender,
        name: name,
        tone: tone,
        keywords: keywords,
        target-audience: target-audience,
        active: true
      }
    )
    (var-set brand-voice-counter new-brand-id)
    (ok new-brand-id)
  )
)

;; Create content with brand voice alignment
(define-public (create-content
  (brand-id uint)
  (title (string-ascii 100))
  (body (string-utf8 500))
  (platform uint)
  (scheduled-time uint)
  )
  (let
    (
      (new-content-id (+ (var-get content-counter) u1))
    )
    (asserts! (is-valid-platform platform) err-invalid-platform)
    (asserts! (is-some (get-brand-voice brand-id)) err-not-found)
    
    (map-set content-items
      { content-id: new-content-id }
      {
        creator: tx-sender,
        brand-id: brand-id,
        title: title,
        body: body,
        platform: platform,
        status: status-draft,
        created-at: stacks-block-height,
        scheduled-time: scheduled-time,
        engagement-score: u0
      }
    )
    (var-set content-counter new-content-id)
    (ok new-content-id)
  )
)

;; Schedule content for optimal posting time
(define-public (schedule-content
  (content-id uint)
  (platform uint)
  (scheduled-time uint)
  (timezone (string-ascii 10))
  (recurring bool)
  )
  (let
    (
      (content (unwrap! (get-content content-id) err-not-found))
      (new-schedule-id (+ (var-get schedule-counter) u1))
    )
    (asserts! (is-eq (get creator content) tx-sender) err-unauthorized)
    (asserts! (is-valid-platform platform) err-invalid-platform)
    
    (map-set content-schedule
      { schedule-id: new-schedule-id }
      {
        content-id: content-id,
        platform: platform,
        scheduled-time: scheduled-time,
        optimal-time: true,
        timezone: timezone,
        recurring: recurring
      }
    )
    
    ;; Update content status to scheduled
    (map-set content-items
      { content-id: content-id }
      (merge content { status: status-scheduled, scheduled-time: scheduled-time })
    )
    
    (var-set schedule-counter new-schedule-id)
    (ok new-schedule-id)
  )
)

;; Add hashtag to library
(define-public (add-hashtag
  (tag (string-ascii 50))
  (category (string-ascii 30))
  (platform uint)
  (popularity-score uint)
  )
  (let
    (
      (new-hashtag-id (+ (var-get hashtag-counter) u1))
    )
    (asserts! (is-valid-platform platform) err-invalid-platform)
    
    (map-set hashtag-library
      { hashtag-id: new-hashtag-id }
      {
        tag: tag,
        category: category,
        popularity-score: popularity-score,
        platform: platform,
        times-used: u0
      }
    )
    (var-set hashtag-counter new-hashtag-id)
    (ok new-hashtag-id)
  )
)

;; Update hashtag usage count
(define-public (use-hashtag (hashtag-id uint))
  (let
    (
      (hashtag (unwrap! (get-hashtag hashtag-id) err-not-found))
      (current-uses (get times-used hashtag))
    )
    (map-set hashtag-library
      { hashtag-id: hashtag-id }
      (merge hashtag { times-used: (+ current-uses u1) })
    )
    (ok true)
  )
)

;; Publish content
(define-public (publish-content (content-id uint))
  (let
    (
      (content (unwrap! (get-content content-id) err-not-found))
    )
    (asserts! (is-eq (get creator content) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status content) status-scheduled) err-invalid-input)
    
    (map-set content-items
      { content-id: content-id }
      (merge content { status: status-published })
    )
    (ok true)
  )
)

;; Update engagement score
(define-public (update-engagement-score (content-id uint) (score uint))
  (let
    (
      (content (unwrap! (get-content content-id) err-not-found))
    )
    (asserts! (is-eq (get creator content) tx-sender) err-unauthorized)
    
    (map-set content-items
      { content-id: content-id }
      (merge content { engagement-score: score })
    )
    (ok true)
  )
)

;; Set platform optimization parameters
(define-public (set-platform-optimization
  (platform uint)
  (max-length uint)
  (optimal-hashtags uint)
  (best-post-times (list 3 uint))
  (engagement-multiplier uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-platform platform) err-invalid-platform)
    
    (map-set platform-optimization
      { platform: platform }
      {
        max-length: max-length,
        optimal-hashtags: optimal-hashtags,
        best-post-times: best-post-times,
        engagement-multiplier: engagement-multiplier
      }
    )
    (ok true)
  )
)

;; Grant content permissions to users
(define-public (grant-permissions
  (user principal)
  (brand-id uint)
  (can-create bool)
  (can-schedule bool)
  (can-publish bool)
  )
  (let
    (
      (brand-voice (unwrap! (get-brand-voice brand-id) err-not-found))
    )
    (asserts! (is-eq (get owner brand-voice) tx-sender) err-unauthorized)
    
    (map-set content-permissions
      { user: user, brand-id: brand-id }
      {
        can-create: can-create,
        can-schedule: can-schedule,
        can-publish: can-publish
      }
    )
    (ok true)
  )
)

;; Archive old content
(define-public (archive-content (content-id uint))
  (let
    (
      (content (unwrap! (get-content content-id) err-not-found))
    )
    (asserts! (is-eq (get creator content) tx-sender) err-unauthorized)
    
    (map-set content-items
      { content-id: content-id }
      (merge content { status: status-archived })
    )
    (ok true)
  )
)


;; title: content-creation-engine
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

