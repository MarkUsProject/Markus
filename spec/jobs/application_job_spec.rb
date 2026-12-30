describe ApplicationJob do
  describe '.accesses_repositories_in_bulk' do
    # jobs need a class name to determine their queue
    let(:job_class) do
      stub_const('BulkAccessTestJob', Class.new(ApplicationJob))
      BulkAccessTestJob.class_eval do
        accesses_repositories_in_bulk

        def perform
          Repository.get_class.track_bulk_access
        end
      end
      BulkAccessTestJob
    end

    it 'performs the job inside a bulk_access block' do
      stub_const('Repository::AbstractRepository::BULK_ACCESS_RELEASE_INTERVAL', 1)
      # repository accesses only trigger releases inside a bulk_access block
      expect(GC).to receive(:start).once
      job_class.perform_now
    end
  end

  describe 'enqueue' do
    it 'stores the id of the current user in the status' do
      user = create(:instructor).user
      job = Current.set(user: user) { ApplicationJob.perform_later }
      expect(ActiveJob::Status.get(job.job_id)[:user_id]).to eq user.id
    end

    it 'stores no user when none is set' do
      job = ApplicationJob.perform_later
      expect(ActiveJob::Status.get(job.job_id)[:user_id]).to be_nil
    end
  end

  describe '.from_status' do
    it 'returns the job class named in the status' do
      expect(ApplicationJob.from_status({ job_class: 'SplitPdfJob' })).to eq SplitPdfJob
    end

    it 'accepts a class left in the cache by an older version' do
      expect(ApplicationJob.from_status({ job_class: SplitPdfJob })).to eq SplitPdfJob
    end

    it 'resolves a namespaced job name' do
      stub_const('Outer::NamedJob', Class.new(ApplicationJob))
      expect(ApplicationJob.from_status({ job_class: 'Outer::NamedJob' })).to eq Outer::NamedJob
    end

    [nil, '', 'File', 'Kernel', 'ApplicationController', 'NoSuchJob', 'system("ls")', 'split_pdf_job',
     123].each do |value|
      it "returns nil for #{value.inspect}" do
        expect(ApplicationJob.from_status({ job_class: value })).to be_nil
      end
    end
  end

  it 'stores the job class name, not the class, in the status' do
    expect(SplitPdfJob.new.tap { |job| job.run_callbacks(:enqueue) { true } }.status[:job_class]).to eq 'SplitPdfJob'
  end

  [AutoMatchJob, CreateGroupsJob, DownloadSubmissionsJob, SplitPdfJob, SubmissionsJob].each do |job|
    it "#{job} accesses repositories in bulk" do
      expect(job.__callbacks[:perform].map(&:kind)).to include(:around)
    end
  end
end
