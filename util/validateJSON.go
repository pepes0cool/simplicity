package util

import (
	"fmt"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"strings"
)

func NormalizeActiveType(activeType db.ActiveType) (db.ActiveType, error) {
	switch strings.ToUpper(string(activeType)) {
	case string(db.ActiveTypeVERYACTIVE):
		return db.ActiveTypeVERYACTIVE, nil
	case string(db.ActiveTypeMODERATELYACTIVE):
		return db.ActiveTypeMODERATELYACTIVE, nil
	case string(db.ActiveTypeLIGHTLYACTIVE):
		return db.ActiveTypeLIGHTLYACTIVE, nil
	case string(db.ActiveTypeNOTVERYACTIVE):
		return db.ActiveTypeNOTVERYACTIVE, nil
	default:
		return "", fmt.Errorf("invalid active type: %s", activeType)
	}
}

var validUserGoal = []db.UserGoal{
	db.UserGoalWEIGHTLOSS,
	db.UserGoalMUSCLEGAIN,
	db.UserGoalIMPROVEENDURANCE,
	db.UserGoalINCREASESTRENGTH,
	db.UserGoalFLEXIBILITY,
	db.UserGoalSTRESSRELIEF,
	db.UserGoalGENERALFITNESS,
	db.UserGoalSPORTSPERFORMANCE,
	db.UserGoalHEALTHMANAGEMENT,
	db.UserGoalBALANCEANDSTABILITY,
}

func NormalizeGoals(goals []db.UserGoal) ([]db.UserGoal, error) {
	var normalizedGoals []db.UserGoal
	for _, goal := range goals {
		isValid := false
		for _, validGoal := range validUserGoal {
			if strings.EqualFold(string(goal), string(validGoal)) {
				normalizedGoals = append(normalizedGoals, validGoal)
				isValid = true
				break
			}
		}
		if !isValid {
			return nil, fmt.Errorf("invalid goal: %s", goal)
		}
	}
	return normalizedGoals, nil
}

func IsValidUserRole(role *db.UserRole) bool {
	validRoles := map[db.UserRole]bool{
		db.UserRoleUSER:         true,
		db.UserRoleADMIN:        true,
		db.UserRoleTRAINER:      true,
		db.UserRoleNUTRITIONIST: true,
	}
	return validRoles[*role]
}
