;; Content Management Contract
;; Handles content creation, metadata, and tracking

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-CONTENT-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-CREATOR-NOT-FOUND (err u403))

;; Data Variables
(define-data-var next-content-id uint u1)

;; Data Maps
(define-map content
  { content-id: uint }
  {
    creator-id: uint,
    title: (string-ascii 200),
    description: (string-ascii 1000),
    content-type: (string-ascii 50),
    category: (string-ascii 50),
    tags: (string-ascii 200),
    created-at: uint,
    updated-at: uint,
    is-premium: bool,
    price: uint,
    status: (string-ascii 20),
    duration: uint
  }
)

(define-map content-stats
  { content-id: uint }
  {
    view-count: uint,
    like-count: uint,
    comment-count: uint,
    share-count: uint,
    total-earnings: uint,
    last-viewed: uint
  }
)

(define-map creator-content
  { creator-id: uint, content-index: uint }
  { content-id: uint }
)

(define-map creator-content-count
  { creator-id: uint }
  { count: uint }
)

;; Public Functions

;; Create new content
(define-public (create-content
  (creator-id uint)
  (title (string-ascii 200))
  (description (string-ascii 1000))
  (content-type (string-ascii 50))
  (category (string-ascii 50))
  (tags (string-ascii 200))
  (is-premium bool)
  (price uint)
  (duration uint)
)
  (let
    (
      (content-id (var-get next-content-id))
      (current-count (default-to u0 (get count (map-get? creator-content-count { creator-id: creator-id }))))
    )
    ;; Validate input
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (<= (len title) u200) ERR-INVALID-INPUT)
    (asserts! (<= (len description) u1000) ERR-INVALID-INPUT)
    (asserts! (> (len content-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len category) u0) ERR-INVALID-INPUT)
    (asserts! (<= (len tags) u200) ERR-INVALID-INPUT)
    (asserts! (> duration u0) ERR-INVALID-INPUT)

    ;; Create content record
    (map-set content
      { content-id: content-id }
      {
        creator-id: creator-id,
        title: title,
        description: description,
        content-type: content-type,
        category: category,
        tags: tags,
        created-at: block-height,
        updated-at: block-height,
        is-premium: is-premium,
        price: price,
        status: "active",
        duration: duration
      }
    )

    ;; Initialize content stats
    (map-set content-stats
      { content-id: content-id }
      {
        view-count: u0,
        like-count: u0,
        comment-count: u0,
        share-count: u0,
        total-earnings: u0,
        last-viewed: u0
      }
    )

    ;; Add to creator's content list
    (map-set creator-content
      { creator-id: creator-id, content-index: current-count }
      { content-id: content-id }
    )

    ;; Update creator content count
    (map-set creator-content-count
      { creator-id: creator-id }
      { count: (+ current-count u1) }
    )

    ;; Increment next ID
    (var-set next-content-id (+ content-id u1))

    (ok content-id)
  )
)

;; Update content metadata
(define-public (update-content
  (content-id uint)
  (title (string-ascii 200))
  (description (string-ascii 1000))
  (category (string-ascii 50))
  (tags (string-ascii 200))
  (is-premium bool)
  (price uint)
)
  (let
    (
      (current-content (unwrap! (map-get? content { content-id: content-id }) ERR-CONTENT-NOT-FOUND))
    )
    ;; Validate input
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (<= (len title) u200) ERR-INVALID-INPUT)
    (asserts! (<= (len description) u1000) ERR-INVALID-INPUT)
    (asserts! (> (len category) u0) ERR-INVALID-INPUT)
    (asserts! (<= (len tags) u200) ERR-INVALID-INPUT)

    ;; Update content record
    (map-set content
      { content-id: content-id }
      (merge current-content {
        title: title,
        description: description,
        category: category,
        tags: tags,
        is-premium: is-premium,
        price: price,
        updated-at: block-height
      })
    )

    (ok true)
  )
)

;; Record content view
(define-public (record-view (content-id uint))
  (let
    (
      (current-stats (default-to
        {
          view-count: u0,
          like-count: u0,
          comment-count: u0,
          share-count: u0,
          total-earnings: u0,
          last-viewed: u0
        }
        (map-get? content-stats { content-id: content-id })
      ))
    )
    ;; Check if content exists
    (asserts! (is-some (map-get? content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)

    ;; Update view count
    (map-set content-stats
      { content-id: content-id }
      (merge current-stats {
        view-count: (+ (get view-count current-stats) u1),
        last-viewed: block-height
      })
    )

    (ok true)
  )
)

;; Record content interaction
(define-public (record-interaction (content-id uint) (interaction-type (string-ascii 20)))
  (let
    (
      (current-stats (default-to
        {
          view-count: u0,
          like-count: u0,
          comment-count: u0,
          share-count: u0,
          total-earnings: u0,
          last-viewed: u0
        }
        (map-get? content-stats { content-id: content-id })
      ))
    )
    ;; Check if content exists
    (asserts! (is-some (map-get? content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)

    ;; Fixed type mismatch by ensuring all branches return (response bool uint)
    (if (is-eq interaction-type "like")
      (begin
        (map-set content-stats
          { content-id: content-id }
          (merge current-stats {
            like-count: (+ (get like-count current-stats) u1)
          })
        )
        (ok true)
      )
      (if (is-eq interaction-type "comment")
        (begin
          (map-set content-stats
            { content-id: content-id }
            (merge current-stats {
              comment-count: (+ (get comment-count current-stats) u1)
            })
          )
          (ok true)
        )
        (if (is-eq interaction-type "share")
          (begin
            (map-set content-stats
              { content-id: content-id }
              (merge current-stats {
                share-count: (+ (get share-count current-stats) u1)
              })
            )
            (ok true)
          )
          (ok false)
        )
      )
    )
  )
)

;; Update content earnings
(define-public (update-content-earnings (content-id uint) (amount uint))
  (let
    (
      (current-stats (default-to
        {
          view-count: u0,
          like-count: u0,
          comment-count: u0,
          share-count: u0,
          total-earnings: u0,
          last-viewed: u0
        }
        (map-get? content-stats { content-id: content-id })
      ))
    )
    ;; Check if content exists
    (asserts! (is-some (map-get? content { content-id: content-id })) ERR-CONTENT-NOT-FOUND)

    ;; Update earnings
    (map-set content-stats
      { content-id: content-id }
      (merge current-stats {
        total-earnings: (+ (get total-earnings current-stats) amount)
      })
    )

    (ok true)
  )
)

;; Read-only Functions

;; Get content by ID
(define-read-only (get-content (content-id uint))
  (map-get? content { content-id: content-id })
)

;; Get content stats
(define-read-only (get-content-stats (content-id uint))
  (map-get? content-stats { content-id: content-id })
)

;; Get creator's content by index
(define-read-only (get-creator-content (creator-id uint) (content-index uint))
  (map-get? creator-content { creator-id: creator-id, content-index: content-index })
)

;; Get creator's content count
(define-read-only (get-creator-content-count (creator-id uint))
  (default-to u0 (get count (map-get? creator-content-count { creator-id: creator-id })))
)

;; Get next content ID
(define-read-only (get-next-content-id)
  (var-get next-content-id)
)
