module AvatarUpload
  extend ActiveSupport::Concern

  private
    def save_avatar(record, upload, context: nil)
      if upload.is_a?(ActionDispatch::Http::UploadedFile)
        record.save_with_avatar(file: upload.tempfile, filename: upload.original_filename, context: context)
      else
        record.errors.add(:avatar, upload.blank? ? "must be selected" : "must be a file")
        false
      end
    end
end
