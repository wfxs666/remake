import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

const dataSplitRule = {
    test: /[\\/]packages[\\/]data[\\/]|@remake\/data/,
    priority: 40,
    name(id: string) {
        const name = id.split(/[\/\\]/).pop()!
        const baseName = name.substring(0, name.lastIndexOf('.'))
        if (baseName && baseName !== 'index') return `data-${baseName}`
        return null
    },
}

// https://vitejs.dev/config/
export default defineConfig({
    plugins: [
        react(),
        // Capacitor/Android WebView 的本地服务器不支持 CORS 模式加载，
        // 移除 Vite 注入的 crossorigin 属性以避免模块脚本被拦截（黑屏问题）
        {
            name: 'strip-crossorigin-for-webview',
            transformIndexHtml: html => html.replace(/\s+crossorigin(?==|\s|>)/g, ''),
        },
    ],
    resolve: { tsconfigPaths: true },
    base: './',
    build: {
        target: 'chrome107', // 对齐 React 19 的最低浏览器要求，避免更旧 WebView 语法报错
        chunkSizeWarningLimit: 1500,
        rolldownOptions: {
            output: {
                codeSplitting: {
                    minSize: 1024,
                    groups: [dataSplitRule],
                },
            },
        },
    },
})
