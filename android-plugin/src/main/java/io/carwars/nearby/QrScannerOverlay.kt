package io.carwars.nearby

import android.app.Activity
import android.app.Dialog
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.SurfaceTexture
import android.util.Size
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout

/**
 * Full-screen dialog hosting the camera preview [TextureView], gold viewfinder reticle, and
 * Cancel button for [QrScannerController].
 */
internal class QrScannerOverlay(
    private val displayRotationProvider: () -> Int,
    private val onSurfaceReady: (TextureView, Int, Int) -> Unit,
    private val onSurfaceDestroyed: () -> Unit,
    private val onCancelRequested: () -> Unit,
) {
    private var dialog: Dialog? = null
    private var textureView: TextureView? = null
    private var previewSize: Size = Size(960, 540)

    fun show(act: Activity) {
        val root = FrameLayout(act).apply { setBackgroundColor(Color.BLACK) }
        val tv = TextureView(act)
        textureView = tv
        root.addView(tv, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT,
        ))
        root.addView(ReticleView(act), FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT,
        ))
        val cancelBtn = Button(act).apply {
            text = "✕"
            textSize = 20f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.argb(180, 28, 22, 20))
            setPadding(36, 18, 36, 18)
            setOnClickListener { onCancelRequested() }
        }
        val btnLp = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT,
            Gravity.TOP or Gravity.END,
        ).apply { setMargins(0, 32, 36, 0) }
        root.addView(cancelBtn, btnLp)

        val dlg = Dialog(act, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
        dlg.setContentView(root)
        dlg.setCancelable(true)
        dlg.setOnCancelListener { onCancelRequested() }
        dlg.setOnDismissListener { onCancelRequested() }
        dialog = dlg
        tv.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(st: SurfaceTexture, w: Int, h: Int) =
                onSurfaceReady(tv, w, h)
            override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, w: Int, h: Int) =
                applyTransform(tv, w, h)
            override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean {
                onSurfaceDestroyed()
                return true
            }
            override fun onSurfaceTextureUpdated(st: SurfaceTexture) = Unit
        }
        dlg.show()
    }

    fun updatePreviewSize(size: Size, vw: Int, vh: Int) {
        previewSize = size
        textureView?.let { applyTransform(it, vw, vh) }
    }

    fun dismiss(act: Activity?) {
        val dlg = dialog
        dialog = null
        textureView = null
        act?.runOnUiThread { runCatching { dlg?.dismiss() } }
    }

    private fun applyTransform(tv: TextureView, vw: Int, vh: Int) {
        if (vw <= 0 || vh <= 0) return
        val rot = displayRotationProvider()
        val m = Matrix()
        val cx = vw / 2f
        val cy = vh / 2f
        if (rot == Surface.ROTATION_90 || rot == Surface.ROTATION_270) {
            val bufW = previewSize.width.toFloat()
            val bufH = previewSize.height.toFloat()
            val viewRect = RectF(0f, 0f, vw.toFloat(), vh.toFloat())
            val bufRect = RectF(0f, 0f, bufH, bufW)
            bufRect.offset(cx - bufRect.centerX(), cy - bufRect.centerY())
            m.setRectToRect(viewRect, bufRect, Matrix.ScaleToFit.FILL)
            val scale = maxOf(vh / bufH, vw / bufW)
            m.postScale(scale, scale, cx, cy)
            m.postRotate(90f * (rot - 2), cx, cy)
        } else if (rot == Surface.ROTATION_180) {
            m.postRotate(180f, cx, cy)
        }
        tv.setTransform(m)
    }

    private class ReticleView(ctx: Context) : View(ctx) {
        private val dim = Paint().apply { color = Color.argb(130, 0, 0, 0) }
        private val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(255, 214, 87)
            style = Paint.Style.STROKE
            strokeWidth = 6f
        }
        override fun onDraw(canvas: Canvas) {
            val w = width.toFloat()
            val h = height.toFloat()
            val side = minOf(w, h) * 0.62f
            val l = (w - side) / 2f
            val t = (h - side) / 2f
            val r = l + side
            val b = t + side
            canvas.drawRect(0f, 0f, w, t, dim)
            canvas.drawRect(0f, b, w, h, dim)
            canvas.drawRect(0f, t, l, b, dim)
            canvas.drawRect(r, t, w, b, dim)
            canvas.drawRoundRect(l, t, r, b, 18f, 18f, border)
        }
    }
}
