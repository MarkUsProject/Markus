describe 'shared/_poll_job.js.erb' do
  let(:job) { SplitPdfJob.perform_later }

  before { session[:job_id] = job.job_id }

  it 'polls with the callbacks of the job named in the status' do
    render partial: 'shared/poll_job', formats: :js
    expect(rendered).to include("poll_job('#{job.job_id}'")
  end

  it 'clears the job id when the status names no job class' do
    ActiveJob::Status.get(job.job_id)[:job_class] = 'Kernel'
    render partial: 'shared/poll_job', formats: :js
    expect(rendered).not_to include('poll_job(')
    expect(session[:job_id]).to be_nil
  end
end
