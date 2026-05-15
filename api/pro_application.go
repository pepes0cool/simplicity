package api

import (
	"database/sql"
	"errors"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type ApplyProRequest struct {
	RequestedRole      db.UserRole `json:"requested_role" binding:"required,oneof=TRAINER NUTRITIONIST"`
	LicenseNumber      string      `json:"license_number" binding:"required"`
	IssuingAuthority   string      `json:"issuing_authority" binding:"required"`
	LicenseDocumentURL string      `json:"license_document_url" binding:"required,url"`
	Specialty          string      `json:"specialty" binding:"required"`
}

type ProfessionalApplicationResponse struct {
	ID                 int32                `json:"id"`
	UserID             int32                `json:"user_id"`
	RequestedRole      db.UserRole          `json:"requested_role"`
	LicenseNumber      string               `json:"license_number"`
	IssuingAuthority   string               `json:"issuing_authority"`
	LicenseDocumentUrl string               `json:"license_document_url"`
	Specialty          string               `json:"specialty"`
	Status             db.ApplicationStatus `json:"status"`
	StaffNote          *string              `json:"staff_note,omitempty"`
	ReviewedBy         *int32               `json:"reviewed_by,omitempty"`
	ReviewedAt         *time.Time           `json:"reviewed_at,omitempty"`
	CreatedAt          time.Time            `json:"created_at"`
	UpdatedAt          time.Time            `json:"updated_at"`
}

func toProApplicationResponse(app db.ProfessionalApplication) ProfessionalApplicationResponse {
	resp := ProfessionalApplicationResponse{
		ID:                 app.ID,
		UserID:             app.UserID,
		RequestedRole:      app.RequestedRole,
		LicenseNumber:      app.LicenseNumber,
		IssuingAuthority:   app.IssuingAuthority,
		LicenseDocumentUrl: app.LicenseDocumentUrl,
		Specialty:          app.Specialty,
		Status:             app.Status,
		CreatedAt:          app.CreatedAt,
		UpdatedAt:          app.UpdatedAt,
	}

	if app.StaffNote.Valid {
		resp.StaffNote = &app.StaffNote.String
	}
	if app.ReviewedBy.Valid {
		resp.ReviewedBy = &app.ReviewedBy.Int32
	}
	if app.ReviewedAt.Valid {
		resp.ReviewedAt = &app.ReviewedAt.Time
	}

	return resp
}

func (server *Server) ApplyForProfessionalRole(ctx *gin.Context) {
	var req ApplyProRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	// 1. Check for pending or recently rejected applications
	lastApp, err := server.store.GetProApplicationByUserID(ctx, payload.User.ID)
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong. Please try again.")
		return
	}

	if err == nil {
		if lastApp.Status == db.ApplicationStatusPENDING {
			writeCatalogError(ctx, http.StatusConflict, "PRO_APP_PENDING", "You already have a pending application.")
			return
		}

		if lastApp.Status == db.ApplicationStatusREJECTED {
			oneWeekAgo := time.Now().AddDate(0, 0, -7)
			if lastApp.CreatedAt.After(oneWeekAgo) {
				writeCatalogError(ctx, http.StatusForbidden, "PRO_APP_COOLDOWN", "Please wait at least 7 days before re-applying.")
				return
			}
		}
	}

	// 2. Create the application
	arg := db.CreateProApplicationParams{
		UserID:             payload.User.ID,
		RequestedRole:      req.RequestedRole,
		LicenseNumber:      req.LicenseNumber,
		IssuingAuthority:   req.IssuingAuthority,
		LicenseDocumentUrl: req.LicenseDocumentURL,
		Specialty:          req.Specialty,
	}

	app, err := server.store.CreateProApplication(ctx, arg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Could not submit your application. Please try again.")
		return
	}

	server.notifyProApplicationSubmitted(ctx, payload.User.ToDBUser(), app.RequestedRole, app.ID)

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "Application submitted successfully! Our staff will review it soon.",
		Data: map[string]interface{}{
			"application": toProApplicationResponse(app),
		},
	})
}

func (server *Server) ListProfessionalApplications(ctx *gin.Context) {
	statusStr := ctx.Query("status")
	var status db.NullApplicationStatus
	if statusStr != "" {
		status = db.NullApplicationStatus{
			ApplicationStatus: db.ApplicationStatus(statusStr),
			Valid:             true,
		}
	}

	apps, err := server.store.ListApplicationsByStatus(ctx, status)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Could not retrieve applications.")
		return
	}

	var responseApps []ProfessionalApplicationResponse
	for _, app := range apps {
		responseApps = append(responseApps, toProApplicationResponse(app))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"applications": responseApps,
		},
	})
}

type ReviewProRequest struct {
	Status    db.ApplicationStatus `json:"status" binding:"required,oneof=APPROVED REJECTED"`
	StaffNote string               `json:"staff_note"`
}

func (server *Server) ReviewProfessionalApplication(ctx *gin.Context) {
	idStr := ctx.Param("id")
	idInt, err := strconv.ParseInt(idStr, 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	id := int32(idInt)

	var req ReviewProRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var reviewedApplication db.ProfessionalApplication

	// Start a transaction to ensure both application update and user role change succeed
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		// 1. Get the application
		app, err := q.GetApplicationByID(ctx, id)
		if err != nil {
			return err
		}

		if app.Status != db.ApplicationStatusPENDING {
			return errors.New("application is no longer pending")
		}
		reviewedApplication = app

		// 2. Update the application status
		_, err = q.ReviewApplication(ctx, db.ReviewApplicationParams{
			ID:         id,
			Status:     req.Status,
			StaffNote:  sql.NullString{String: req.StaffNote, Valid: true},
			ReviewedBy: sql.NullInt32{Int32: payload.User.ID, Valid: true},
		})
		if err != nil {
			return err
		}

		// 3. If approved, update user role and create professional profile
		if req.Status == db.ApplicationStatusAPPROVED {
			// Update user role
			_, err = q.UpdateUserRole(ctx, db.UpdateUserRoleParams{
				ID:   app.UserID,
				Role: app.RequestedRole,
			})
			if err != nil {
				return err
			}

			// Create/Update professional profile
			_, err = q.CreateProfessionalProfile(ctx, db.CreateProfessionalProfileParams{
				UserID:           app.UserID,
				Specialty:        app.Specialty,
				LicenseNumber:    app.LicenseNumber,
				IssuingAuthority: app.IssuingAuthority,
			})
			if err != nil {
				return err
			}
		}

		return nil
	})

	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "NOT_FOUND", "Application not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Could not review application.")
		return
	}

	server.notifyProApplicationReviewed(
		ctx,
		reviewedApplication.UserID,
		payload.User.ToDBUser(),
		reviewedApplication.RequestedRole,
		req.Status,
		req.StaffNote,
		reviewedApplication.ID,
	)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Application reviewed successfully.",
	})
}

func (server *Server) GetMyApplicationStatus(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	app, err := server.store.GetProApplicationByUserID(ctx, payload.User.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusOK, ResponseAPI{
				Success: true,
				Message: "No application found.",
			})
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Could not retrieve application status.")
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"application": toProApplicationResponse(app),
		},
	})
}
