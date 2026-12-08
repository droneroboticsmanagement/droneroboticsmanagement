/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      colors: {
        drone: {
          400: '#5bd58b',
          500: '#28b96b',
          900: '#14301f',
        },
      },
    },
  },
  plugins: [],
}
