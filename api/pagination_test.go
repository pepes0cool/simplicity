package api

import (
	"reflect"
	"testing"
)

func Test_buildPaginatedData(t *testing.T) {
	type args struct {
		items    interface{}
		page     int64
		pageSize int64
		total    int64
	}
	tests := []struct {
		name string
		args args
		want map[string]interface{}
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := buildPaginatedData(tt.args.items, tt.args.page, tt.args.pageSize, tt.args.total); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("buildPaginatedData() = %v, want %v", got, tt.want)
			}
		})
	}
}
