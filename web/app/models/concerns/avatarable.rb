module Avatarable
  extend ActiveSupport::Concern

  CONTENT_TYPES = %w[ image/jpeg image/png image/gif image/webp ].freeze
  MAXIMUM_SIZE = 5.megabytes
  VARIANT_VERSION = 1

  included do
    has_one_attached :avatar do |attachment|
      attachment.variant :thumbnail, resize_to_fill: [ 256, 256 ], format: :webp
    end

    validate :acceptable_avatar
  end

  def save_with_avatar(upload = nil)
    return save if upload.blank?
    return avatar_error("must be a JPEG, PNG, GIF or WebP image") unless upload.is_a?(ActionDispatch::Http::UploadedFile)
    return avatar_error("must be smaller than 5 MB") if upload.size > MAXIMUM_SIZE

    require "vips"

    content_type = Marcel::MimeType.for(upload.tempfile, name: upload.original_filename)
    return avatar_error("must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPES.include?(content_type)

    upload.tempfile.rewind
    blob = ActiveStorage::Blob.create_and_upload!(
      io: upload.tempfile, filename: upload.original_filename, content_type: content_type, identify: false
    )
    blob.variant(resize_to_fill: [ 256, 256 ], format: :webp).processed

    self.avatar = blob
    save
  rescue Vips::Error, ActiveStorage::InvariableError
    avatar_error("could not be processed")
  ensure
    blob.purge_later if blob&.persisted? && !blob.attachments.exists?
  end

  def avatar_version
    avatar.attached? ? avatar.blob.id : "placeholder"
  end

  private
    def acceptable_avatar
      return unless avatar.attached?

      errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPES.include?(avatar.blob.content_type)
      errors.add(:avatar, "must be smaller than 5 MB") if avatar.blob.byte_size > MAXIMUM_SIZE
    end

    def avatar_error(message)
      errors.add(:avatar, message)
      false
    end
end
