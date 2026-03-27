# Notification V1 Spec

## Purpose

This document defines the first production-ready notification system for Simplicity.

Notification V1 must support:

- In-app popup alerts while the app is open
- Push notifications while the app is backgrounded or closed
- A bell/inbox screen that stores notification history
- Future reminder features without redesigning the system

## Product Goals

1. Deliver the same important event consistently across popup, push, and inbox.
2. Keep notification history inside the product through a bell icon and unread badge.
3. Provide a backend event model that can later power reminders, community events, and sharing flows.
4. Keep notification payloads simple and stable enough for mobile deep-linking.

## Non-Goals For V1

- Fine-grained notification preferences per event type
- Email and SMS delivery
- Notification grouping by thread
- Scheduled reminders with complex recurrence rules
- Rich media push campaigns

## Channels

### 1. In-app popup

Shown when the app is foregrounded and the notification is important enough to interrupt the current screen.

Examples:

- Connection request received
- Workout shared with you
- Meal plan shared with you
- Someone commented on your post
- Someone replied to your comment
- Reminder due now

### 2. Push notification

Shown when the app is backgrounded or closed.

Examples:

- New share
- New connection request
- Reminder due
- Reply or comment on subscribed content

### 3. Bell inbox

Always store the notification in-app unless the event is explicitly marked as ephemeral.

V1 rule:

- All product notifications in this spec are stored in inbox.

## UX Requirements

### Bell icon

- Visible in the app shell once V1 is shipped
- Shows unread badge count
- Tapping opens notification inbox

### Inbox screen

Each item should include:

- icon
- title
- body
- timestamp
- unread/read state
- optional thumbnail
- optional CTA or deep link destination

Basic actions:

- open notification
- mark one as read
- mark all as read

V1 optional actions:

- delete one notification

### In-app popup

Popup should:

- appear above current screen without full navigation
- auto-dismiss after a short delay unless actionable
- navigate to destination if the user taps it
- mark the notification as read when opened

## Event Types

V1 event types:

| Type | Meaning |
| --- | --- |
| `CONNECTION_REQUEST_RECEIVED` | Another user requested a friend or professional connection |
| `CONNECTION_REQUEST_ACCEPTED` | Your connection request was accepted |
| `WORKOUT_SHARED` | Someone shared or assigned a workout to you |
| `MEAL_PLAN_SHARED` | Someone shared or assigned a meal plan to you |
| `POST_COMMENTED` | Someone commented on your post |
| `COMMENT_REPLIED` | Someone replied to your comment |
| `POST_REACTED` | Someone liked or disliked your post |
| `COMMENT_REACTED` | Someone liked or disliked your comment |
| `REMINDER_WORKOUT` | Workout reminder |
| `REMINDER_MEAL` | Meal reminder |
| `SYSTEM_ANNOUNCEMENT` | App-level system notice |
| `SECURITY_ALERT` | Security-sensitive notification such as password change or session warning |

Recommended first-wave implementation:

- `CONNECTION_REQUEST_RECEIVED`
- `CONNECTION_REQUEST_ACCEPTED`
- `WORKOUT_SHARED`
- `MEAL_PLAN_SHARED`
- `POST_COMMENTED`
- `COMMENT_REPLIED`
- `REMINDER_WORKOUT`
- `REMINDER_MEAL`

## Notification Payload Contract

Every notification should have a stable payload shape.

```json
{
  "id": 123,
  "type": "WORKOUT_SHARED",
  "title": "New workout shared with you",
  "body": "Alex shared Upper Body Strength with you.",
  "priority": "high",
  "is_read": false,
  "created_at": "2026-03-26T12:00:00Z",
  "read_at": null,
  "actor": {
    "id": 45,
    "name": "Alex"
  },
  "entity": {
    "type": "workout",
    "id": 88
  },
  "deep_link": "/workouts/88",
  "image_url": null
}
```

Required fields:

- `id`
- `type`
- `title`
- `body`
- `priority`
- `is_read`
- `created_at`

Recommended fields:

- `read_at`
- `actor`
- `entity`
- `deep_link`
- `image_url`

## Title and Body Writing Rules

1. Keep both title and body in English.
2. Titles should be concise and scannable.
3. Bodies should identify the actor and target when possible.
4. Avoid raw ids in user-facing copy.
5. Avoid vague text like "You have a new update."

Examples:

- Title: `New workout shared with you`
- Body: `Alex shared Lower Body Power with you.`

- Title: `New comment on your post`
- Body: `Jamie commented on your post in Strength.`

## Priority Levels

Use three priority levels:

- `high`
- `normal`
- `low`

V1 rules:

- `high`: connection requests, shares, reminders due now, security alerts
- `normal`: comments, replies, accepted requests
- `low`: reactions, informational announcements

Priority affects:

- whether foreground popup is shown
- notification ordering
- push delivery importance

## Delivery Rules By Event Type

| Event type | Inbox | Push | Foreground popup |
| --- | --- | --- | --- |
| `CONNECTION_REQUEST_RECEIVED` | yes | yes | yes |
| `CONNECTION_REQUEST_ACCEPTED` | yes | yes | yes |
| `WORKOUT_SHARED` | yes | yes | yes |
| `MEAL_PLAN_SHARED` | yes | yes | yes |
| `POST_COMMENTED` | yes | yes | yes |
| `COMMENT_REPLIED` | yes | yes | yes |
| `POST_REACTED` | yes | optional | no |
| `COMMENT_REACTED` | yes | optional | no |
| `REMINDER_WORKOUT` | yes | yes | yes |
| `REMINDER_MEAL` | yes | yes | yes |
| `SYSTEM_ANNOUNCEMENT` | yes | optional | optional |
| `SECURITY_ALERT` | yes | yes | yes |

## Deep Link Rules

Each notification type should point to a stable screen destination.

| Event type | Deep link target |
| --- | --- |
| `CONNECTION_REQUEST_RECEIVED` | connection requests screen |
| `CONNECTION_REQUEST_ACCEPTED` | profile or connections screen |
| `WORKOUT_SHARED` | workout detail screen |
| `MEAL_PLAN_SHARED` | meal plan detail screen |
| `POST_COMMENTED` | post detail screen |
| `COMMENT_REPLIED` | post detail screen scrolled to comment |
| `REMINDER_WORKOUT` | workouts tab or active workout screen |
| `REMINDER_MEAL` | meals tab or diary screen |

## Backend Data Model

V1 should add at least two tables.

### `notifications`

Recommended columns:

- `id` bigint primary key
- `user_id` bigint not null
- `type` varchar not null
- `title` varchar not null
- `body` text not null
- `priority` varchar not null default `normal`
- `actor_user_id` bigint null
- `entity_type` varchar null
- `entity_id` bigint null
- `deep_link` varchar null
- `image_url` varchar null
- `is_read` boolean not null default `false`
- `read_at` timestamp null
- `created_at` timestamp not null default now()

Indexes:

- `(user_id, is_read, created_at desc)`
- `(user_id, created_at desc)`

### `device_push_tokens`

Recommended columns:

- `id` bigint primary key
- `user_id` bigint not null
- `platform` varchar not null
- `push_token` varchar not null
- `device_id` varchar null
- `app_version` varchar null
- `is_active` boolean not null default `true`
- `last_seen_at` timestamp not null default now()
- `created_at` timestamp not null default now()
- `updated_at` timestamp not null default now()

Constraints:

- unique active token per push token

## Backend API

### Register push token

`POST /api/notifications/devices`

Request:

```json
{
  "platform": "ios",
  "push_token": "token-value",
  "device_id": "optional-device-id",
  "app_version": "1.0.0"
}
```

Response:

```json
{
  "success": true,
  "message": "Push token registered."
}
```

### Delete or deactivate push token

`DELETE /api/notifications/devices`

Request:

```json
{
  "push_token": "token-value"
}
```

### List notifications

`GET /api/notifications?page=1&page_size=20&unread_only=false`

Response:

```json
{
  "success": true,
  "data": {
    "items": [],
    "page": 1,
    "page_size": 20,
    "total": 0,
    "unread_count": 0
  }
}
```

### Get unread count

`GET /api/notifications/unread_count`

Response:

```json
{
  "success": true,
  "data": {
    "unread_count": 3
  }
}
```

### Mark one as read

`POST /api/notifications/:id/read`

### Mark many as read

`POST /api/notifications/read`

Request:

```json
{
  "notification_ids": [1, 2, 3]
}
```

### Mark all as read

`POST /api/notifications/read_all`

## Event Creation Strategy

Application features should not manually duplicate notification formatting in many places.

Preferred approach:

1. Feature action happens
2. Backend service emits a domain event
3. Notification service builds title, body, deep link, and priority
4. Notification record is saved
5. Push is attempted for active device tokens
6. If recipient is online in-app, websocket or polling can surface popup

If V1 needs lower complexity, the system may skip a formal event bus and call a shared notification service directly from handlers or transaction services.

## Notification Service Interface

Recommended backend service method:

```go
CreateNotification(ctx, CreateNotificationParams{
    UserID:      recipientID,
    Type:        "WORKOUT_SHARED",
    ActorUserID: &senderID,
    EntityType:  ptr("workout"),
    EntityID:    ptr(workoutID),
    Title:       "New workout shared with you",
    Body:        "Alex shared Upper Body Strength with you.",
    Priority:    "high",
    DeepLink:    ptr("/workouts/88"),
})
```

## Read-State Rules

1. Notification is unread when first created.
2. Opening a notification detail marks it as read.
3. Opening the inbox does not automatically mark all as read.
4. Badge count is based on unread inbox notifications only.

## Reminder Support

V1 must leave room for reminder notifications.

Recommended future reminder sources:

- workout schedule
- meal schedule
- hydration reminders
- sleep reminders

V1 preparation:

- keep generic `type`, `entity_type`, `entity_id`, and `deep_link`
- keep push and inbox unified
- allow notifications with no actor

## Mobile Requirements

The mobile app will need:

- push-token registration on sign-in
- push-token cleanup on logout
- bell icon with unread badge
- notifications inbox screen
- foreground popup presenter
- deep-link routing from push payload and inbox taps

Recommended Flutter packages later:

- push: `firebase_messaging`
- local presentation: `flutter_local_notifications`

## Inbox Screen V1 Layout

Recommended sections:

1. Header with title `Notifications`
2. Optional `Mark all as read`
3. List ordered by newest first
4. Empty state: `No notifications yet.`

Recommended item layout:

- leading icon
- title
- body
- relative time
- unread dot

## Event-to-Notification Mapping For Current Product

### Immediate V1 candidates

| Feature event | Notification type | Notes |
| --- | --- | --- |
| friend or coach request sent to me | `CONNECTION_REQUEST_RECEIVED` | high priority |
| my request accepted | `CONNECTION_REQUEST_ACCEPTED` | high priority |
| workout assigned to me | `WORKOUT_SHARED` | high priority |
| meal plan assigned to me | `MEAL_PLAN_SHARED` | high priority |
| someone comments on my forum post | `POST_COMMENTED` | normal priority |
| someone replies to my comment | `COMMENT_REPLIED` | normal priority |
| scheduled workout reminder fires | `REMINDER_WORKOUT` | high priority |
| scheduled meal reminder fires | `REMINDER_MEAL` | high priority |

### Later candidates

- post reactions
- comment reactions
- nearby connection suggestions
- trainer follow-up reminders

## Error Handling For Notification APIs

These APIs should reuse the error catalog.

Suggested codes:

- `NOTIFICATION_NOT_FOUND`
- `NOTIFICATION_ACCESS_FORBIDDEN`
- `NOTIFICATION_LIST_FAILED`
- `NOTIFICATION_MARK_READ_FAILED`
- `NOTIFICATION_DEVICE_TOKEN_INVALID`
- `NOTIFICATION_DEVICE_TOKEN_REGISTER_FAILED`
- `NOTIFICATION_PUSH_SEND_FAILED`

User-facing messages:

- `Notification was not found.`
- `You do not have permission to access this notification.`
- `Unable to load notifications right now.`
- `Unable to update notification status right now.`
- `Push token is invalid.`
- `Unable to register this device for notifications right now.`

## V1 Rollout Plan

1. Add DB tables for inbox notifications and push tokens.
2. Add backend notification service and API endpoints.
3. Add Flutter token registration and basic push setup.
4. Add bell icon, unread badge, and inbox screen.
5. Add in-app popup presenter.
6. Connect first event sources:
   - shared workout
   - shared meal plan
   - connection requests
   - comments and replies
7. Add reminders after the base system is stable.

## Implementation Notes For This Repo

Based on the current codebase:

- There is no notification backend yet.
- There is no push token storage yet.
- There is no mobile bell screen yet.
- Community is not connected on mobile yet.

That makes notification a good foundational feature to build before full community and nearby UX.
