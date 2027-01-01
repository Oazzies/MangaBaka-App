package dev.oazzies.mangabaka_app.widget

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build

/** Saves the taps some time after the last one, also while the app is closed. */
class WidgetJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        WidgetBridge.of(this).sync { isDone -> jobFinished(params, !isDone) }
        return true
    }

    override fun onStopJob(params: JobParameters) = true

    companion object {
        private const val ID = 7301

        /** As long as the undo is there. */
        const val TAP_DELAY_MILLIS = 10_000L

        /** Starts over when one is waiting already. */
        fun schedule(context: Context, delayMillis: Long = TAP_DELAY_MILLIS) {
            val job = JobInfo.Builder(ID, ComponentName(context, WidgetJob::class.java))
                .setMinimumLatency(delayMillis)
                .setPersisted(true)
            // No deadline: newer versions refuse one this short.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) job.setPriority(JobInfo.PRIORITY_HIGH)
            context.getSystemService(JobScheduler::class.java).schedule(job.build())
        }
    }
}
