shared_examples 'background job' do
  before do
    clear_enqueued_jobs
    clear_performed_jobs
  end

  after do
    clear_enqueued_jobs
    clear_performed_jobs
  end

  let(:job) { described_class.perform_later(*job_args) }

  it 'enqueues a job' do
    expect { job }.to have_enqueued_job(described_class)
  end

  it 'adds the job_class to status' do
    expect(job.status[:job_class]).to eq(described_class.name)
  end
end

shared_examples 'autotest jobs' do
  context 'and the rate limit has been hit' do
    before do
      allow_any_instance_of(described_class).to receive(:send_request!).and_raise(
        AutomatedTestsHelper::AutotestApi::LimitExceededException
      )
    end

    it 'reschedules the job one minute later' do
      expect { subject }.to have_enqueued_job(described_class).exactly(:once)
                                                              .at(a_value_within(1.second).of(1.minute.from_now))
    end
  end
end
