package dev.oazzies.mangabaka_app.widget

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.PersistableBundle
import android.os.SystemClock

/** Saves the taps some time after the last one, also while the app is closed. */
class WidgetJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        val run = params.extras.getLong(RUN)
        val onDone = { isDone: Boolean ->
            runs.remove(run)
            jobFinished(params, !isDone)
        }
        runs[run] = onDone
        WidgetBridge.of(this).sync(onDone)
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        runs.remove(params.extras.getLong(RUN))?.let(WidgetBridge.of(this)::stopped)
        return true
    }

    companion object {
        private const val ID = 7301

        private const val RUN = "run"

        /** Android may start the next one before it stops the one that it replaces. */
        private val runs = mutableMapOf<Long, (isDone: Boolean) -> Unit>()
        val isRunning get() = runs.isNotEmpty()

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
            JobInfo.Builder(ID, ComponentName(context, WidgetJob::class.java))
                .setPersisted(true)
                .setExtras(PersistableBundle().apply { putLong(RUN, SystemClock.elapsedRealtimeNanos()) })
    }
}
