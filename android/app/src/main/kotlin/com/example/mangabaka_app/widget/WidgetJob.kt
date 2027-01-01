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
    private var onDone: ((isDone: Boolean) -> Unit)? = null

    override fun onStartJob(params: JobParameters): Boolean {
        isRunning = true
        val onDone = { isDone: Boolean ->
            isRunning = false
            jobFinished(params, !isDone)
        }
        this.onDone = onDone
        WidgetBridge.of(this).sync(onDone)
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        isRunning = false
        onDone?.let(WidgetBridge.of(this)::stopped)
        return true
    }

    companion object {
        private const val ID = 7301

        var isRunning = false
            private set

        /** As long as the undo is there. */
        const val TAP_DELAY_MILLIS = 10_000L

        /** Starts over when one is waiting already. */
        fun schedule(context: Context, delayMillis: Long = TAP_DELAY_MILLIS) {
            val scheduler = context.getSystemService(JobScheduler::class.java)
            // Newer versions hold other jobs back for up to half an hour. This kind starts at once,
            // so the wait is in WidgetBridge, and it is refused when the app used its share of them.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val job = builder(context).setExpedited(true).build()
                if (scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS) return
            }
            scheduler.schedule(builder(context).setMinimumLatency(delayMillis).build())
        }

        private fun builder(context: Context) =
            JobInfo.Builder(ID, ComponentName(context, WidgetJob::class.java)).setPersisted(true)
    }
}
