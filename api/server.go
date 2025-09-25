package api

import (
	"fmt"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
)

type Server struct {
	config     util.Config
	store      db.Store
	tokenMaker token.Maker
	router     *gin.Engine
}

func NewServer(config util.Config, store db.Store) (*Server, error) {
	tokenMaker, err := token.NewPasetoMaker(config.TokenSymmetricKey)
	if err != nil {
		return nil, fmt.Errorf("can not create a token maker: %w", err)
	}
	server := &Server{
		config:     config,
		store:      store,
		tokenMaker: tokenMaker,
	}
	server.SetUpRouter()
	return server, nil
}

func (server *Server) SetUpRouter() {
	router := gin.Default()
	router.POST("/api/register", server.RegisterUser)
	server.router = router
}

func errorResponse(err error) gin.H {
	return gin.H{"error": err.Error()}
}

func (server *Server) Start(address string) error {
	return server.router.Run(address)
}

//func (server *Server) UpgradeToWS(c *gin.Context) (*websocket.Conn, error) {
//	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
//	if err != nil {
//		fmt.Printf("Failed to upgrade to WebSocket: %v\n", err)
//		return nil, err
//	}
//	return conn, nil
//}
