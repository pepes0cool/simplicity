package api

import (
	"errors"
	"testing"

	"github.com/lib/pq"
)

func Test_isUniqueViolation(t *testing.T) {
	type args struct {
		err error
	}
	tests := []struct {
		name string
		args args
		want bool
	}{
		{
			name: "NilError",
			args: args{err: nil},
			want: false,
		},
		{
			name: "NonPqError",
			args: args{err: errors.New("some error")},
			want: false,
		},
		{
			name: "UniqueViolationPqError",
			args: args{err: &pq.Error{Code: "23505"}},
			want: true,
		},
		{
			name: "OtherPqError",
			args: args{err: &pq.Error{Code: "23503"}},
			want: false,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := isUniqueViolation(tt.args.err); got != tt.want {
				t.Errorf("isUniqueViolation() = %v, want %v", got, tt.want)
			}
		})
	}
}
