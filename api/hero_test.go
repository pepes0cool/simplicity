package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

func Test_calculateUpgradeCost(t *testing.T) {
	tests := []struct {
		name  string
		level int32
		want  int32
	}{
		{name: "Level 1", level: 1, want: 100},
		{name: "Level 2", level: 2, want: 303},
		{name: "Level 10", level: 10, want: 3981},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := calculateUpgradeCost(tt.level); got != tt.want {
				t.Errorf("calculateUpgradeCost() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_newHeroResponse(t *testing.T) {
	hero := db.Hero{
		ID:          1,
		Uuid:        uuid.New(),
		Status:      "ACTIVE",
		Name:        sql.NullString{String: "Test Hero", Valid: true},
		BaseHp:      sql.NullInt32{Int32: 100, Valid: true},
		BaseDmg:     sql.NullInt32{Int32: 10, Valid: true},
		HpGrowth:    10,
		DmgGrowth:   2,
		IsExclusive: false,
		UnlockCoins: 500,
	}
	tests := []struct {
		name string
		hero db.Hero
		want HeroResponse
	}{
		{
			name: "Basic",
			hero: hero,
			want: HeroResponse{
				ID:          hero.ID,
				Uuid:        hero.Uuid.String(),
				Status:      hero.Status,
				Name:        hero.Name.String,
				BaseHp:      hero.BaseHp.Int32,
				BaseDmg:     hero.BaseDmg.Int32,
				HpGrowth:    hero.HpGrowth,
				DmgGrowth:   hero.DmgGrowth,
				Level:       1,
				IsExclusive: hero.IsExclusive,
				UnlockCoins: hero.UnlockCoins,
				UpgradeCost: calculateUpgradeCost(1),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := newHeroResponse(tt.hero)
			got.CreatedAt = tt.want.CreatedAt // Ignore created_at for comparison
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("newHeroResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_newUserHeroResponse(t *testing.T) {
	row := db.ListUserHeroesRow{
		HeroID:      1,
		HeroName:    sql.NullString{String: "Hero 1", Valid: true},
		BaseHp:      sql.NullInt32{Int32: 100, Valid: true},
		BaseDmg:     sql.NullInt32{Int32: 10, Valid: true},
		HpGrowth:    10,
		DmgGrowth:   2,
		CurrentHp:   120,
		CurrentDmg:  14,
		Level:       3,
		UnlockCoins: 500,
		CreatedAt:   time.Now(),
	}
	tests := []struct {
		name string
		row  db.ListUserHeroesRow
		want HeroResponse
	}{
		{
			name: "Basic",
			row:  row,
			want: HeroResponse{
				ID:          row.HeroID,
				Name:        row.HeroName.String,
				Status:      "ACTIVE",
				BaseHp:      row.BaseHp.Int32,
				BaseDmg:     row.BaseDmg.Int32,
				HpGrowth:    row.HpGrowth,
				DmgGrowth:   row.DmgGrowth,
				CurrentHp:   row.CurrentHp,
				CurrentDmg:  row.CurrentDmg,
				Level:       row.Level,
				UnlockCoins: row.UnlockCoins,
				UpgradeCost: calculateUpgradeCost(row.Level),
				CreatedAt:   row.CreatedAt,
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := newUserHeroResponse(tt.row)
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("newUserHeroResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_AdminInitHeroUpload(t *testing.T) {
	tests := []struct {
		name          string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			buildStubs: func(store *mockAdminStore) {
				store.initializeHeroFn = func(ctx context.Context, uuid uuid.UUID) (db.Hero, error) {
					return db.Hero{Uuid: uuid}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{
				store: store,
				Cloud: &CloudOps{
					S3Storage: &mockCloudStorage{},
				},
			}
			recorder := httptest.NewRecorder()

			request, err := http.NewRequest(http.MethodPost, "/api/admin/heroes/setup", nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.AdminInitHeroUpload(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_AdminFinalizeHero(t *testing.T) {
	heroUuid := uuid.New()
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"uuid":         heroUuid.String(),
				"name":         "Hero 1",
				"base_hp":      100,
				"base_dmg":     10,
				"hp_growth":    10,
				"dmg_growth":   2,
				"idle_url":     "http://idle.gif",
				"attack_url":   "http://attack.gif",
				"hurt_url":     "http://hurt.gif",
				"death_url":    "http://death.gif",
				"unlock_coins": 500,
			},
			buildStubs: func(store *mockAdminStore) {
				store.finalizeHeroFn = func(ctx context.Context, arg db.FinalizeHeroParams) (db.Hero, error) {
					return db.Hero{
						ID:          1,
						Uuid:        arg.Uuid,
						Name:        arg.Name,
						BaseHp:      arg.BaseHp,
						BaseDmg:     arg.BaseDmg,
						HpGrowth:    arg.HpGrowth,
						DmgGrowth:   arg.DmgGrowth,
						IdleUrl:     arg.IdleUrl,
						AttackUrl:   arg.AttackUrl,
						HurtUrl:     arg.HurtUrl,
						DeathUrl:    arg.DeathUrl,
						UnlockCoins: arg.UnlockCoins,
						Status:      "ACTIVE",
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/admin/heroes", bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.AdminFinalizeHero(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ListHeroes(t *testing.T) {
	tests := []struct {
		name          string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			buildStubs: func(store *mockAdminStore) {
				store.listHeroesFn = func(ctx context.Context, arg db.ListHeroesParams) ([]db.Hero, error) {
					return []db.Hero{{ID: 1, Name: sql.NullString{String: "Hero 1", Valid: true}}}, nil
				}
				store.countHeroesFn = func(ctx context.Context) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			request, err := http.NewRequest(http.MethodGet, "/api/heroes", nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.ListHeroes(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestHeroSkillEffect_Validate(t *testing.T) {
	tests := []struct {
		name    string
		e       *HeroSkillEffect
		wantErr bool
	}{
		{name: "MultiplierOK", e: &HeroSkillEffect{Type: "multiplier", Stat: "damage", Value: 1.5}, wantErr: false},
		{name: "MultiplierMissingStat", e: &HeroSkillEffect{Type: "multiplier", Value: 1.5}, wantErr: true},
		{name: "HealOK", e: &HeroSkillEffect{Type: "heal", Value: 50}, wantErr: false},
		{name: "ShieldOK", e: &HeroSkillEffect{Type: "shield", Value: 50}, wantErr: false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if err := tt.e.Validate(); (err != nil) != tt.wantErr {
				t.Errorf("HeroSkillEffect.Validate() error = %v, wantErr %v", err, tt.wantErr)
			}
		})
	}
}

func TestServer_AdminCreateHeroSkill(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"hero_id":     1,
				"name":        "Skill 1",
				"description": "Desc",
				"skill_effect": gin.H{
					"type":  "multiplier",
					"stat":  "damage",
					"value": 1.5,
				},
				"duration":     5,
				"cooldown":     10,
				"unlock_coins": 100,
			},
			buildStubs: func(store *mockAdminStore) {
				store.createHeroSkillFn = func(ctx context.Context, arg db.CreateHeroSkillParams) (db.HeroSkill, error) {
					return db.HeroSkill{ID: 1}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/admin/heroes/skills", bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request

			server.AdminCreateHeroSkill(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ListUserHeroes(t *testing.T) {
	tests := []struct {
		name          string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			buildStubs: func(store *mockAdminStore) {
				store.listUserHeroesFn = func(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error) {
					return []db.ListUserHeroesRow{{HeroID: 1, HeroName: sql.NullString{String: "Hero 1", Valid: true}}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			request, err := http.NewRequest(http.MethodGet, "/api/user/heroes", nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.ListUserHeroes(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetHeroDetail(t *testing.T) {
	tests := []struct {
		name          string
		id            string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			id:   "1",
			buildStubs: func(store *mockAdminStore) {
				store.getHeroFn = func(ctx context.Context, id int32) (db.Hero, error) {
					return db.Hero{ID: 1, Name: sql.NullString{String: "Hero 1", Valid: true}}, nil
				}
				store.listHeroSkillsFn = func(ctx context.Context, heroID int32) ([]db.HeroSkill, error) {
					return []db.HeroSkill{{ID: 1, Name: "Skill 1"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/heroes/%s", tt.id)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Params = []gin.Param{{Key: "id", Value: tt.id}}

			server.GetHeroDetail(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetUserHeroDetail(t *testing.T) {
	tests := []struct {
		name          string
		id            string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			id:   "1",
			buildStubs: func(store *mockAdminStore) {
				store.getUserHeroFn = func(ctx context.Context, arg db.GetUserHeroParams) (db.UserHero, error) {
					return db.UserHero{ID: 1, HeroID: 1, Level: 1}, nil
				}
				store.getHeroFn = func(ctx context.Context, id int32) (db.Hero, error) {
					return db.Hero{ID: 1, Name: sql.NullString{String: "Hero 1", Valid: true}}, nil
				}
				store.listHeroSkillsFn = func(ctx context.Context, heroID int32) ([]db.HeroSkill, error) {
					return []db.HeroSkill{{ID: 1, Name: "Skill 1"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/user/heroes/%s", tt.id)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Params = []gin.Param{{Key: "id", Value: tt.id}}
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.GetUserHeroDetail(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_UpgradeUserHero(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{"hero_id": 1},
			buildStubs: func(store *mockAdminStore) {
				store.getUserHeroFn = func(ctx context.Context, arg db.GetUserHeroParams) (db.UserHero, error) {
					return db.UserHero{ID: 1, HeroID: 1, Level: 1, IsUnlocked: true}, nil
				}
				store.subtractUserCoinsFn = func(ctx context.Context, arg db.SubtractUserCoinsParams) (int32, error) {
					return 0, nil
				}
				store.upgradeUserHeroFn = func(ctx context.Context, arg db.UpgradeUserHeroParams) (db.UserHero, error) {
					return db.UserHero{ID: 1, HeroID: 1, Level: 2, IsUnlocked: true}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/user/heroes/upgrade", bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.UpgradeUserHero(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_UnlockUserHero(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{"hero_id": 1},
			buildStubs: func(store *mockAdminStore) {
				store.getHeroFn = func(ctx context.Context, id int32) (db.Hero, error) {
					return db.Hero{ID: 1, UnlockCoins: 500}, nil
				}
				store.subtractUserCoinsFn = func(ctx context.Context, arg db.SubtractUserCoinsParams) (int32, error) {
					return 0, nil
				}
				store.createUserHeroFn = func(ctx context.Context, arg db.CreateUserHeroParams) (db.UserHero, error) {
					return db.UserHero{ID: 1, HeroID: 1, IsUnlocked: true}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			server := &Server{store: store}
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/user/heroes/unlock", bytes.NewReader(data))
			require.NoError(t, err)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.UnlockUserHero(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}
