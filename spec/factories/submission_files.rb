FactoryBot.define do
  factory :submission_file do
    association :submission
    filename { "#{Faker::Lorem.word}.txt" }
    path { submission.grouping.assignment.repository_folder || Faker::Lorem.word }

    factory :image_submission_file do
      filename { "#{Faker::Lorem.word}.jpg" }
    end

    factory :pdf_submission_file do
      filename { "#{Faker::Lorem.word}.pdf" }
    end

    factory :notebook_submission_file do
      filename { "#{Faker::Lorem.word}.ipynb" }
    end

    factory :rmd_submission_file do
      filename { "#{Faker::Lorem.word}.Rmd" }
    end
  end

  factory :submission_file_with_repo, parent: :submission_file do
    after(:create) do |sf|
      # Add the file directly to the submission's revision, since a new commit would create a later revision
      sf.submission.grouping.group.access_repo do |repo|
        revision = repo.get_revision(sf.submission.revision_identifier)
        file = Repository::RevisionFile.new(revision.revision_identifier, name: sf.filename, path: sf.path)
        revision.__add_file(file, sf.filename)
      end
    end

    factory :image_submission_file_with_repo do
      filename { "#{Faker::Lorem.word}.jpg" }
    end

    factory :pdf_submission_file_with_repo do
      filename { "#{Faker::Lorem.word}.pdf" }
    end

    factory :notebook_submission_file_with_repo do
      filename { "#{Faker::Lorem.word}.ipynb" }
    end
  end

  factory :rmd_submission_file_with_repo do
    filename { "#{Faker::Lorem.word}.Rmd" }
  end
end
