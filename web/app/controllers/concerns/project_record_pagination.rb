module ProjectRecordPagination
  private
    def set_record_page(records)
      @page = current_page_from records
        .preload(:favorites, user: :avatar_attachment, recordable: :rich_text_body)
        .order(created_at: :desc, id: :desc)
      raise ActiveRecord::RecordNotFound if @page.number > @page.recordset.page_count
    end

    def current_page_param
      params[:page].to_s
    end

    def set_post_page
      set_record_page @project.records.posts
      unless request.format.json?
        @post_message_counts = Message.where(discussable: @page.records.to_a).group(:discussable_id).count
      end
    end
end
