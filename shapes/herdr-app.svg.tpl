<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 24 24">
  <title>Herdr</title>
  <desc>A ram's head for 20 pixels, after the ram of Herdr's own icon: the curled horn, the face and one eye. The gap around the horn is a mask, because the bar's SVG engine ignores clip paths.</desc>
  <mask id="horn" maskUnits="userSpaceOnUse" x="0" y="0" width="24" height="24">
    <rect width="24" height="24" fill="#fff"/>
    <path d="M9.6 5.2C11.6 1.4 21.6 1.6 21.6 9.6C21.6 16.4 11.8 16.4 12.4 10.4C12.8 7.4 17 7.6 16.8 10.4" fill="none" stroke="#000" stroke-width="5.3" stroke-linecap="round"/>
  </mask>
  <path d="M9.5 5C6 7 3 11.6 1.2 16C.2 18.6 1.8 20.8 4.4 20.6C8 20.4 10.6 19.6 12.6 17.4L14 12Z" fill="{{ icon_main }}" mask="url(#horn)"/>
  <path d="M9.6 5.2C11.6 1.4 21.6 1.6 21.6 9.6C21.6 16.4 11.8 16.4 12.4 10.4C12.8 7.4 17 7.6 16.8 10.4" fill="none" stroke="{{ icon_main }}" stroke-width="3.1" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="7.3" cy="11.6" r="1.15" fill="{{ icon_mark }}"/>
</svg>
