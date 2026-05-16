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
		{
			name: "Normal Pagination",
			args: args{
				items:    []string{"a", "b"},
				page:     1,
				pageSize: 10,
				total:    20,
			},
			want: map[string]interface{}{
				"items":       []string{"a", "b"},
				"page":        int64(1),
				"page_size":   int64(10),
				"total":       int64(20),
				"total_pages": int64(2),
				"has_next":    true,
			},
		},
		{
			name: "Last Page",
			args: args{
				items:    []string{"c", "d"},
				page:     2,
				pageSize: 10,
				total:    20,
			},
			want: map[string]interface{}{
				"items":       []string{"c", "d"},
				"page":        int64(2),
				"page_size":   int64(10),
				"total":       int64(20),
				"total_pages": int64(2),
				"has_next":    false,
			},
		},
		{
			name: "Zero Total",
			args: args{
				items:    []string{},
				page:     1,
				pageSize: 10,
				total:    0,
			},
			want: map[string]interface{}{
				"items":       []string{},
				"page":        int64(1),
				"page_size":   int64(10),
				"total":       int64(0),
				"total_pages": int64(0),
				"has_next":    false,
			},
		},
		{
			name: "Invalid Inputs",
			args: args{
				items:    nil,
				page:     -1,
				pageSize: 0,
				total:    -5,
			},
			want: map[string]interface{}{
				"items":       nil,
				"page":        int64(1),
				"page_size":   int64(1),
				"total":       int64(0),
				"total_pages": int64(0),
				"has_next":    false,
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := buildPaginatedData(tt.args.items, tt.args.page, tt.args.pageSize, tt.args.total); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("buildPaginatedData() = %v, want %v", got, tt.want)
			}
		})
	}
}
