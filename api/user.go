package api

import (
	db "Simplicity/db/sqlc"
	"github.com/gin-gonic/gin"
)

func (server *Server) RegisterUser(ctx *gin.Context) {
	var createUserParam db.CreateUserParams
	
}
