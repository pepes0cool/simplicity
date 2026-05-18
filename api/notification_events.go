package api

import (
	"context"
	"database/sql"
	"log"
	"strconv"
	"strings"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

const (
	notificationPriorityHigh   = "high"
	notificationPriorityNormal = "normal"
	notificationPriorityLow    = "low"
)

const (
	notificationTypeConnectionRequestReceived = "CONNECTION_REQUEST_RECEIVED"
	notificationTypeConnectionRequestAccepted = "CONNECTION_REQUEST_ACCEPTED"
	notificationTypeConnectionRequestRejected = "CONNECTION_REQUEST_REJECTED"
	notificationTypeDirectMessageReceived     = "DIRECT_MESSAGE_RECEIVED"
	notificationTypeProApplicationSubmitted   = "PRO_APPLICATION_SUBMITTED"
	notificationTypeProApplicationApproved    = "PRO_APPLICATION_APPROVED"
	notificationTypeProApplicationRejected    = "PRO_APPLICATION_REJECTED"
	notificationTypePostCommentReceived       = "POST_COMMENT_RECEIVED"
	notificationTypePostReactionReceived      = "POST_REACTION_RECEIVED"
	notificationTypeCommentReactionReceived   = "COMMENT_REACTION_RECEIVED"
	notificationTypeChallengeJoinConfirmed    = "CHALLENGE_JOIN_CONFIRMED"
	notificationTypeChallengeEndingSoon       = "CHALLENGE_ENDING_SOON"
	notificationTypeChallengeMissedToday      = "CHALLENGE_MISSED_TODAY"
	notificationTypeChallengeCompleted        = "CHALLENGE_COMPLETED"
	notificationTypeChallengeRecommended      = "CHALLENGE_RECOMMENDED"
	notificationTypeWelcome                   = "WELCOME"
	notificationTypeAIPlanUpdated             = "AI_PLAN_UPDATED"
	notificationTypeAIPlanRecommended         = "AI_PLAN_RECOMMENDED"
	notificationTypeAIPlanWorkoutRemoved      = "AI_PLAN_WORKOUT_REMOVED"
	notificationTypeAIPlanMealPlanRemoved     = "AI_PLAN_MEAL_PLAN_REMOVED"
	notificationTypeMealPlanRecommended       = "MEAL_PLAN_RECOMMENDED"
	notificationTypeWorkoutRecommended        = "WORKOUT_RECOMMENDED"
	notificationTypeSubscriptionActivated     = "SUBSCRIPTION_ACTIVATED"
	notificationTypeSubscriptionRenewed       = "SUBSCRIPTION_RENEWED"
	notificationTypeSubscriptionRenewalDue    = "SUBSCRIPTION_RENEWAL_DUE"
	notificationTypeSubscriptionExpired       = "SUBSCRIPTION_EXPIRED"
	notificationTypeSubscriptionAutoRenewOff  = "SUBSCRIPTION_AUTO_RENEW_OFF"
)

func notificationDisplayName(user db.User) string {
	fullName := strings.TrimSpace(strings.TrimSpace(user.FirstName) + " " + strings.TrimSpace(user.LastName))
	if fullName != "" {
		return fullName
	}
	if strings.TrimSpace(user.Email) != "" {
		return strings.TrimSpace(user.Email)
	}
	return "Someone"
}

func notificationRoleLabel(role db.UserRole) string {
	switch role {
	case db.UserRoleTRAINER:
		return "trainer"
	case db.UserRoleNUTRITIONIST:
		return "nutritionist"
	default:
		return strings.ToLower(string(role))
	}
}

func notificationPreview(text string, limit int) string {
	trimmed := strings.Join(strings.Fields(strings.TrimSpace(text)), " ")
	if limit <= 0 || len(trimmed) <= limit {
		return trimmed
	}
	if limit <= 3 {
		return trimmed[:limit]
	}
	return trimmed[:limit-3] + "..."
}

func (server *Server) createNotificationBestEffort(ctx context.Context, params CreateNotificationParams) {
	if params.UserID == 0 {
		return
	}
	if _, err := server.CreateNotification(ctx, params); err != nil {
		log.Printf("create notification %s for user %d failed: %v", params.Type, params.UserID, err)
	}
}

func (server *Server) notifyWelcomeUser(ctx context.Context, user db.User) {
	firstName := strings.TrimSpace(user.FirstName)
	body := "Congratulations on creating your Simplicity account. Your fitness and nutrition workspace is ready, with personalized tools to help you plan, track, and progress with confidence."
	if firstName != "" {
		body = "Congratulations, " + firstName + ". Your Simplicity account is ready, with personalized fitness and nutrition tools to help you plan, track, and progress with confidence."
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     user.ID,
		Type:       notificationTypeWelcome,
		Title:      "Welcome to Simplicity",
		Body:       body,
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("user"),
		EntityID:   notificationValidInt32Ptr(user.ID),
		DeepLink:   notificationStringPtr("/profile"),
		ImageURL:   notificationNullStringPtr(user.ProfilePictureUrl),
	})
}

func (server *Server) notifyConnectionRequestReceived(ctx context.Context, requester db.User, recipientID int32, connectionType db.ConnectionType) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      recipientID,
		Type:        notificationTypeConnectionRequestReceived,
		Title:       "New connection request",
		Body:        notificationDisplayName(requester) + " sent you a " + strings.ToLower(string(connectionType)) + " request.",
		Priority:    notificationPriorityNormal,
		ActorUserID: &requester.ID,
		EntityType:  notificationStringPtr("connection_request"),
		EntityID:    &requester.ID,
		DeepLink:    notificationStringPtr("/connections/requests"),
		ImageURL:    notificationNullStringPtr(requester.ProfilePictureUrl),
	})
}

func (server *Server) notifyConnectionRequestAccepted(ctx context.Context, actor db.User, recipientID int32, connectionType db.ConnectionType) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      recipientID,
		Type:        notificationTypeConnectionRequestAccepted,
		Title:       "Connection request accepted",
		Body:        notificationDisplayName(actor) + " accepted your " + strings.ToLower(string(connectionType)) + " request.",
		Priority:    notificationPriorityNormal,
		ActorUserID: &actor.ID,
		EntityType:  notificationStringPtr("connection"),
		EntityID:    &actor.ID,
		DeepLink:    notificationStringPtr("/connections"),
		ImageURL:    notificationNullStringPtr(actor.ProfilePictureUrl),
	})
}

func (server *Server) notifyConnectionRequestRejected(ctx context.Context, actor db.User, recipientID int32, connectionType db.ConnectionType) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      recipientID,
		Type:        notificationTypeConnectionRequestRejected,
		Title:       "Connection request declined",
		Body:        notificationDisplayName(actor) + " declined your " + strings.ToLower(string(connectionType)) + " request.",
		Priority:    notificationPriorityLow,
		ActorUserID: &actor.ID,
		EntityType:  notificationStringPtr("connection_request"),
		EntityID:    &actor.ID,
		DeepLink:    notificationStringPtr("/connections"),
		ImageURL:    notificationNullStringPtr(actor.ProfilePictureUrl),
	})
}

func (server *Server) notifyDirectMessageReceived(ctx context.Context, sender db.User, recipientID int32, conversationID int32, content string) {
	preview := notificationPreview(content, 80)
	if preview == "" {
		preview = "sent you a new message."
	} else {
		preview = "sent: " + preview
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      recipientID,
		Type:        notificationTypeDirectMessageReceived,
		Title:       "New message",
		Body:        notificationDisplayName(sender) + " " + preview,
		Priority:    notificationPriorityHigh,
		ActorUserID: &sender.ID,
		EntityType:  notificationStringPtr("chat_conversation"),
		EntityID:    &conversationID,
		DeepLink:    notificationStringPtr("/chats"),
		ImageURL:    notificationNullStringPtr(sender.ProfilePictureUrl),
	})
}

func (server *Server) notifyProApplicationSubmitted(ctx context.Context, applicant db.User, requestedRole db.UserRole, applicationID int32) {
	admins, err := server.store.ListUsers(ctx, db.ListUsersParams{
		Role: db.NullUserRole{
			UserRole: db.UserRoleADMIN,
			Valid:    true,
		},
		LimitCount: 1000,
	})
	if err != nil {
		log.Printf("list admins for notification failed: %v", err)
		return
	}

	for _, admin := range admins {
		if admin.ID == 0 || admin.ID == applicant.ID {
			continue
		}
		server.createNotificationBestEffort(ctx, CreateNotificationParams{
			UserID:      admin.ID,
			Type:        notificationTypeProApplicationSubmitted,
			Title:       "New professional application",
			Body:        notificationDisplayName(applicant) + " submitted a " + notificationRoleLabel(requestedRole) + " application for review.",
			Priority:    notificationPriorityNormal,
			ActorUserID: &applicant.ID,
			EntityType:  notificationStringPtr("professional_application"),
			EntityID:    &applicationID,
			DeepLink:    notificationStringPtr("/pro/applications"),
			ImageURL:    notificationNullStringPtr(applicant.ProfilePictureUrl),
		})
	}
}

func (server *Server) notifyProApplicationReviewed(ctx context.Context, applicantID int32, reviewer db.User, requestedRole db.UserRole, status db.ApplicationStatus, staffNote string, applicationID int32) {
	title := "Application update"
	body := "Your professional application has been updated."
	priority := notificationPriorityNormal

	switch status {
	case db.ApplicationStatusAPPROVED:
		title = "Application approved"
		body = "Your " + notificationRoleLabel(requestedRole) + " application has been approved."
		priority = notificationPriorityHigh
	case db.ApplicationStatusREJECTED:
		title = "Application rejected"
		body = "Your " + notificationRoleLabel(requestedRole) + " application was rejected."
		priority = notificationPriorityHigh
		if note := strings.TrimSpace(staffNote); note != "" {
			body += " Note: " + notificationPreview(note, 120)
		}
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      applicantID,
		Type:        mapApplicationNotificationType(status),
		Title:       title,
		Body:        body,
		Priority:    priority,
		ActorUserID: notificationValidInt32Ptr(reviewer.ID),
		EntityType:  notificationStringPtr("professional_application"),
		EntityID:    &applicationID,
		DeepLink:    notificationStringPtr("/profile"),
		ImageURL:    notificationNullStringPtr(reviewer.ProfilePictureUrl),
	})
}

func mapApplicationNotificationType(status db.ApplicationStatus) string {
	switch status {
	case db.ApplicationStatusAPPROVED:
		return notificationTypeProApplicationApproved
	case db.ApplicationStatusREJECTED:
		return notificationTypeProApplicationRejected
	default:
		return "PRO_APPLICATION_UPDATED"
	}
}

func (server *Server) notifyPostCommentReceived(ctx context.Context, commenter db.User, post db.ForumPost, comment db.ForumComment) {
	if post.UserID == 0 || post.UserID == commenter.ID {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      post.UserID,
		Type:        notificationTypePostCommentReceived,
		Title:       "New comment on your post",
		Body:        notificationDisplayName(commenter) + " commented on your post: " + notificationPreview(comment.Content, 100),
		Priority:    notificationPriorityNormal,
		ActorUserID: &commenter.ID,
		EntityType:  notificationStringPtr("post"),
		EntityID:    &post.ID,
		DeepLink:    notificationStringPtr("/posts/" + notificationInt32ToString(post.ID)),
		ImageURL:    notificationNullStringPtr(commenter.ProfilePictureUrl),
	})
}

func (server *Server) notifyPostReactionReceived(ctx context.Context, reactor db.User, post db.ForumPost, reaction db.ReactionType) {
	if post.UserID == 0 || post.UserID == reactor.ID {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      post.UserID,
		Type:        notificationTypePostReactionReceived,
		Title:       "Your post got a reaction",
		Body:        notificationDisplayName(reactor) + " reacted to your post with " + strings.ToLower(string(reaction)) + ".",
		Priority:    notificationPriorityLow,
		ActorUserID: &reactor.ID,
		EntityType:  notificationStringPtr("post"),
		EntityID:    &post.ID,
		DeepLink:    notificationStringPtr("/posts/" + notificationInt32ToString(post.ID)),
		ImageURL:    notificationNullStringPtr(reactor.ProfilePictureUrl),
	})
}

func (server *Server) notifyCommentReactionReceived(ctx context.Context, reactor db.User, comment db.ForumComment, reaction db.ReactionType) {
	if comment.UserID == 0 || comment.UserID == reactor.ID {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      comment.UserID,
		Type:        notificationTypeCommentReactionReceived,
		Title:       "Your comment got a reaction",
		Body:        notificationDisplayName(reactor) + " reacted to your comment with " + strings.ToLower(string(reaction)) + ".",
		Priority:    notificationPriorityLow,
		ActorUserID: &reactor.ID,
		EntityType:  notificationStringPtr("comment"),
		EntityID:    &comment.ID,
		DeepLink:    notificationStringPtr("/posts/" + notificationInt32ToString(comment.PostID)),
		ImageURL:    notificationNullStringPtr(reactor.ProfilePictureUrl),
	})
}

func (server *Server) notifyChallengeJoinConfirmed(ctx context.Context, user db.User, challengeID int32, title string) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      user.ID,
		Type:        notificationTypeChallengeJoinConfirmed,
		Title:       "Challenge joined",
		Body:        "You joined " + strings.TrimSpace(title) + ".",
		Priority:    notificationPriorityLow,
		ActorUserID: notificationValidInt32Ptr(user.ID),
		EntityType:  notificationStringPtr("challenge"),
		EntityID:    &challengeID,
		DeepLink:    notificationStringPtr("/challenges/" + notificationInt32ToString(challengeID) + "/progress"),
		ImageURL:    notificationNullStringPtr(user.ProfilePictureUrl),
	})
}

func (server *Server) notifyChallengeEndingSoon(ctx context.Context, userID int32, challenge db.Challenge) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeChallengeEndingSoon,
		Title:      "Challenge ending soon",
		Body:       strings.TrimSpace(challenge.Title) + " ends soon. Check in before it closes.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("challenge"),
		EntityID:   &challenge.ID,
		DeepLink:   notificationStringPtr("/challenges/" + notificationInt32ToString(challenge.ID) + "/progress"),
	})
}

func (server *Server) notifyChallengeRecommended(ctx context.Context, userID int32, challenge db.Challenge) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeChallengeRecommended,
		Title:      "Challenge picked for you",
		Body:       "Try the " + strings.TrimSpace(challenge.Title) + " challenge and build healthy habits with the community!",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("challenge"),
		EntityID:   &challenge.ID,
		DeepLink:   notificationStringPtr("/challenges/" + notificationInt32ToString(challenge.ID)),
	})
}

func (server *Server) notifyChallengeMissedToday(ctx context.Context, userID int32, challenge db.Challenge) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeChallengeMissedToday,
		Title:      "Challenge check-in reminder",
		Body:       "You have not checked in today for " + strings.TrimSpace(challenge.Title) + ".",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("challenge"),
		EntityID:   &challenge.ID,
		DeepLink:   notificationStringPtr("/challenges/" + notificationInt32ToString(challenge.ID) + "/progress"),
	})
}

func (server *Server) notifyChallengeCompleted(ctx context.Context, userID int32, challenge db.Challenge) {
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeChallengeCompleted,
		Title:      "Challenge completed",
		Body:       strings.TrimSpace(challenge.Title) + " has ended. Check the final results.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("challenge"),
		EntityID:   &challenge.ID,
		DeepLink:   notificationStringPtr("/challenges/" + notificationInt32ToString(challenge.ID) + "/leaderboard"),
	})
}

func (server *Server) notifyAIPlanUpdated(ctx context.Context, userID int32, plan db.AiPlan, archivedPreviousPlan bool) {
	if userID == 0 || plan.ID == 0 {
		return
	}

	title := "AI Coach plan updated"
	body := "Your AI Coach plan was updated successfully. Review the latest schedule."
	if archivedPreviousPlan {
		title = "New AI plan is ready"
		body = "Your new AI Coach plan is ready. Your previous plan was saved in Plan History for 30 days, so you can restore it anytime."
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeAIPlanUpdated,
		Title:      title,
		Body:       body,
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("ai_plan"),
		EntityID:   notificationValidInt32Ptr(plan.ID),
		DeepLink:   notificationStringPtr("/ai-plans/" + notificationInt32ToString(plan.ID)),
	})
}

func (server *Server) notifyAIPlanRecommended(ctx context.Context, userID int32, plan db.AiPlan) {
	if userID == 0 || plan.ID == 0 {
		return
	}

	title := strings.TrimSpace(plan.Title)
	if title == "" {
		title = "your AI Coach plan"
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeAIPlanRecommended,
		Title:      "AI Coach plan ready",
		Body:       "Review " + title + " and follow your personalized schedule.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("ai_plan"),
		EntityID:   notificationValidInt32Ptr(plan.ID),
		DeepLink:   notificationStringPtr("/ai-plans/" + notificationInt32ToString(plan.ID)),
	})
}

func (server *Server) notifyMealPlanRecommended(ctx context.Context, userID int32, mealPlan db.MealPlan) {
	if userID == 0 || mealPlan.ID == 0 {
		return
	}

	title := strings.TrimSpace(mealPlan.Title)
	if title == "" {
		title = "this meal plan"
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeMealPlanRecommended,
		Title:      "Meal plan picked for you",
		Body:       "Try " + title + " to stay on track with your nutrition goals.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("meal_plan"),
		EntityID:   notificationValidInt32Ptr(mealPlan.ID),
		DeepLink:   notificationStringPtr("/meal-plans/" + notificationInt32ToString(mealPlan.ID)),
	})
}

func (server *Server) notifyWorkoutRecommended(ctx context.Context, userID int32, workout db.Workout) {
	if userID == 0 || workout.ID == 0 {
		return
	}

	title := strings.TrimSpace(workout.Title)
	if title == "" {
		title = "this workout"
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeWorkoutRecommended,
		Title:      "Workout picked for you",
		Body:       "Start " + title + " when you are ready for your next session.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("workout"),
		EntityID:   notificationValidInt32Ptr(workout.ID),
		DeepLink:   notificationStringPtr("/workouts/" + notificationInt32ToString(workout.ID)),
	})
}

func (server *Server) notifyAIPlanWorkoutRemoved(ctx context.Context, userID int32, planID int32, workoutTitle string, actor *db.User) {
	if userID == 0 || planID == 0 {
		return
	}

	body := "A linked workout was removed from your current AI Coach plan. Review the plan before your next session."
	if title := strings.TrimSpace(notificationPreview(workoutTitle, 60)); title != "" {
		body = title + " was removed from your current AI Coach plan. Review the plan before your next session."
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      userID,
		Type:        notificationTypeAIPlanWorkoutRemoved,
		Title:       "Workout removed from AI Coach plan",
		Body:        body,
		Priority:    notificationPriorityNormal,
		ActorUserID: notificationActorIDForRecipient(actor, userID),
		EntityType:  notificationStringPtr("ai_plan"),
		EntityID:    notificationValidInt32Ptr(planID),
		DeepLink:    notificationStringPtr("/ai-plans/" + notificationInt32ToString(planID)),
	})
}

func (server *Server) notifyAIPlanMealPlanRemoved(ctx context.Context, userID int32, planID int32, mealPlanTitle string, actor *db.User) {
	if userID == 0 || planID == 0 {
		return
	}

	body := "A linked meal plan was removed from your current AI Coach plan. Review the plan before logging meals."
	if title := strings.TrimSpace(notificationPreview(mealPlanTitle, 60)); title != "" {
		body = title + " was removed from your current AI Coach plan. Review the plan before logging meals."
	}

	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:      userID,
		Type:        notificationTypeAIPlanMealPlanRemoved,
		Title:       "Meal plan removed from AI Coach plan",
		Body:        body,
		Priority:    notificationPriorityNormal,
		ActorUserID: notificationActorIDForRecipient(actor, userID),
		EntityType:  notificationStringPtr("ai_plan"),
		EntityID:    notificationValidInt32Ptr(planID),
		DeepLink:    notificationStringPtr("/ai-plans/" + notificationInt32ToString(planID)),
	})
}

func (server *Server) notifySubscriptionActivated(ctx context.Context, userID int32, plan db.Plan, subscriptionID int32) {
	if userID == 0 || subscriptionID == 0 {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeSubscriptionActivated,
		Title:      "Plan activated",
		Body:       strings.TrimSpace(plan.Name) + " is now active on your account.",
		Priority:   notificationPriorityHigh,
		EntityType: notificationStringPtr("subscription"),
		EntityID:   notificationValidInt32Ptr(subscriptionID),
		DeepLink:   notificationStringPtr("/subscriptions"),
	})
}

func (server *Server) notifySubscriptionRenewed(ctx context.Context, userID int32, plan db.Plan, subscriptionID int32) {
	if userID == 0 || subscriptionID == 0 {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeSubscriptionRenewed,
		Title:      "Plan renewed",
		Body:       strings.TrimSpace(plan.Name) + " has been renewed successfully.",
		Priority:   notificationPriorityHigh,
		EntityType: notificationStringPtr("subscription"),
		EntityID:   notificationValidInt32Ptr(subscriptionID),
		DeepLink:   notificationStringPtr("/subscriptions"),
	})
}

func (server *Server) notifySubscriptionRenewalDue(ctx context.Context, subscription db.ListSubscriptionsEndingBetweenRow) {
	if subscription.UserID == 0 {
		return
	}
	body := strings.TrimSpace(subscription.PlanName) + " ends soon. Open membership to continue without losing access."
	if subscription.EndDate.Valid {
		body = strings.TrimSpace(subscription.PlanName) + " ends on " + subscription.EndDate.Time.Format("2006-01-02 15:04 MST") + ". Open membership to continue without losing access."
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     subscription.UserID,
		Type:       notificationTypeSubscriptionRenewalDue,
		Title:      "Renewal due soon",
		Body:       body,
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("subscription"),
		EntityID:   notificationValidInt32Ptr(subscription.ID),
		DeepLink:   notificationStringPtr("/subscriptions"),
	})
}

func (server *Server) notifySubscriptionExpired(ctx context.Context, userID int32, plan db.Plan, subscriptionID int32) {
	if userID == 0 || subscriptionID == 0 {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeSubscriptionExpired,
		Title:      "Plan expired",
		Body:       strings.TrimSpace(plan.Name) + " has expired. Renew to restore access.",
		Priority:   notificationPriorityHigh,
		EntityType: notificationStringPtr("subscription"),
		EntityID:   notificationValidInt32Ptr(subscriptionID),
		DeepLink:   notificationStringPtr("/subscriptions"),
	})
}

func (server *Server) notifySubscriptionAutoRenewDisabled(ctx context.Context, userID int32, plan db.Plan, subscriptionID int32) {
	if userID == 0 || subscriptionID == 0 {
		return
	}
	server.createNotificationBestEffort(ctx, CreateNotificationParams{
		UserID:     userID,
		Type:       notificationTypeSubscriptionAutoRenewOff,
		Title:      "Auto-renew turned off",
		Body:       strings.TrimSpace(plan.Name) + " will stay active until the end of the current paid period.",
		Priority:   notificationPriorityNormal,
		EntityType: notificationStringPtr("subscription"),
		EntityID:   notificationValidInt32Ptr(subscriptionID),
		DeepLink:   notificationStringPtr("/subscriptions"),
	})
}

func notificationStringPtr(value string) *string {
	return &value
}

func notificationValidInt32Ptr(value int32) *int32 {
	if value == 0 {
		return nil
	}
	return &value
}

func notificationNullStringPtr(value sql.NullString) *string {
	if !value.Valid || strings.TrimSpace(value.String) == "" {
		return nil
	}
	s := value.String
	return &s
}

func notificationActorIDForRecipient(actor *db.User, recipientID int32) *int32 {
	if actor == nil || actor.ID == 0 || actor.ID == recipientID {
		return nil
	}
	return &actor.ID
}

func notificationInt32ToString(value int32) string {
	return strconv.FormatInt(int64(value), 10)
}
