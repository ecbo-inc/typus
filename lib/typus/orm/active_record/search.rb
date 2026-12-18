module Typus
  module Orm
    module ActiveRecord
      module Search

        include Typus::Orm::Base::Search

        def build_search_conditions(key, value)
          sanitized = ::ActiveRecord::Base.sanitize_sql_like(value.to_s.downcase)
          clauses = []
          binds = []

          typus_search_fields.each do |local_key, local_value|
            next unless safe_search_column?(local_key)

            pattern = case local_value
                      when '=' then sanitized
                      when '^' then "#{sanitized}%"
                      when '@' then "%#{sanitized}%"
                      end
            next unless pattern

            column_name = (local_key.include?('.') ? local_key : "#{table_name}.#{local_key}")
            table_key = (adapter == 'postgresql') ? "LOWER(TEXT(#{column_name}))" : column_name
            clauses << "#{table_key} LIKE ?"
            binds << pattern
          end

          return ["1 = 0"] if clauses.empty?

          [clauses.join(' OR '), *binds]
        end

        def safe_search_column?(local_key)
          parts = local_key.to_s.split('.')
          return false unless parts.length.between?(1, 2)
          return false unless parts.all? { |part| part.match(/\A[a-zA-Z_][a-zA-Z0-9_]*\z/) }

          parts.length == 1 ? column_names.include?(parts.first) : true
        end
        private :safe_search_column?

        # TODO: Use Rails scopes to build the search: where(key => interval)
        def build_filter_interval(interval, key)
          ["#{table_name}.#{key} BETWEEN ? AND ?", interval.first.to_s(:db), interval.last.to_s(:db)]
        end

        def build_my_joins(params)
          query_params = params.to_unsafe_h
          query_params.reject! { |k, _| !model_relationships.keys.include?(k.to_sym) }
          query_params.compact.map { |k, _| k.to_sym }
        end

      end
    end
  end
end
