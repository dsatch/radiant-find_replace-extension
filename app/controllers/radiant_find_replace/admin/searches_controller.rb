module RadiantFindReplace
  module Admin
    class SearchesController < ::ApplicationController
      require_role :designer, :admin,
                   denied_url: { controller: "/admin/pages", action: "index" },
                   denied_message: "You must have designer privileges to perform this action."

      before_action :set_search
      helper_method :criteria

      rescue_from RegexpError, with: :bad_pattern
      rescue_from Regexp::TimeoutError, with: :slow_pattern

      def show
        @results = @search.results if params[:query].present?
      end

      def replace
        replaced = @search.replace(Array(params[:results]), with: params[:replace], user: current_user)
        if replaced.empty?
          flash[:error] = t("radiant_find_replace.nothing_chosen")
        else
          flash[:notice] = t("radiant_find_replace.replaced", count: replaced.sum(&:count), items: t("radiant_find_replace.items", count: replaced.size))
        end
        redirect_to admin_search_path(criteria), status: :see_other
      rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved => e
        flash.now[:error] = t("radiant_find_replace.not_saved", item: name_of(e.record), errors: e.record.errors.full_messages.to_sentence)
        show
        render :show, status: :unprocessable_entity, formats: [:html]
      end

      private

      def set_search
        places = Search.places
        chosen = params[:query].nil? ? places.select(&:default).map(&:name) : places.map(&:name).select { params["include_#{_1}"].present? }
        @search = Search.new(query: params[:query], places: chosen, regex: params[:regex_mode].present?,
                             ignore_case: params[:case_insensitive].present?)
      end

      # The search as address parameters, by their old names.
      def criteria
        { query: @search.query, regex_mode: ("on" if @search.regex), case_insensitive: ("on" if @search.ignore_case) }
          .merge(@search.places.to_h { ["include_#{_1.name}", "on"] }).compact
      end

      def name_of(record)
        record = record.page if record.respond_to?(:page) && record.page
        record.try(:title) || record.try(:name)
      end

      def bad_pattern(error) = refuse(t("radiant_find_replace.bad_pattern", error: error.message))
      def slow_pattern = refuse(t("radiant_find_replace.slow_pattern"))

      def refuse(message)
        @results = nil
        flash.now[:error] = message
        render :show, status: :unprocessable_entity, formats: [:html]
      end
    end
  end
end
