#let report-template(
  title: "",
  body
) = {
  set page(
    paper: "a4",
    margin: (top: 2cm, bottom: 2cm, left: 3cm, right: 2cm),
    footer: context {
      if counter(page).get().first() > 1 [
        #set align(center)
        #set text(size: 11pt)
        #counter(page).display("1")
      ]
    }
  )

  set text(
    size: 14pt,
    lang: "ru"
  )
  
  set par(
    justify: true,
    leading: 0.75em,
    first-line-indent: 1.25cm
  )

  set heading(numbering: "1.1 ")
  show heading: it => [
    #set text(size: 14pt, weight: "bold")
    #set par(first-line-indent: 0cm)
    #v(1.2em)
    #it
    #v(0.8em)
  ]
  
  show heading.where(level: 1): it => [
    #pagebreak(weak: true)
    #set text(size: 14pt, weight: "bold")
    #set par(first-line-indent: 0cm)
    #v(1em)
    #it
    #v(0.8em)
  ]


  set figure.caption(separator: [ — ])
  
  show figure.where(kind: table): set figure.caption(position: top)
  show figure.where(kind: table): it => {
    set align(center)
    it
  }

  show figure.where(kind: image): it => {
    set align(center)
    it
  }


  set math.equation(numbering: "(1)")

  set list(marker: [–])

   show raw: set text(
    font: ("JetBrains Mono", "Iosevka Extended"),
    size: 10pt
  )

  show raw.where(block: true): it => block(
    fill: rgb("#f8f9fa"),
    stroke: 0.5pt + rgb("#d1d5db"),
    inset: 10pt,
    radius: 3pt,
    width: 100%,
    breakable: true, 
    it
  )

  show figure.where(kind: "listing"): set figure.caption(position: top)
  show figure.where(kind: "listing"): it => {
    set align(left)
    it
  }
  show figure.where(kind: table): set block(breakable: true)
  show figure.caption: set block(sticky: true)

  body
}

#let titlepage(
  university: "Федеральное государственное автономное образовательное
    учреждение высшего образования «Национальный исследовательский
    университет ИТМО»",
  faculty: "Факультет программной инженерии и компьютерной техники",
  department: "",
  discipline: "",
  work-number: 1,
  theme: "",
  variant: "",
  students: ("Косов А. А.",),
  teacher: "",
  city: "Санкт-Петербург",
  year: 2026,
) = {
  set page(footer: none)
  
  align(center)[
    #set text(size: 12pt, weight: "bold")
    #upper(university) \
    #if faculty != "" [#upper(faculty) \ ]
    #if department != "" [#department \ ]
    
    #v(4cm)
    
    #text(size: 14pt)[ОТЧЕТ \ ПО ЛАБОРАТОРНОЙ РАБОТЕ № #work-number] \
    #v(0.5em)
    #text(size: 13pt)[по дисциплине «#discipline»] \
    #v(0.5em)
    #text(size: 14pt, weight: "bold")[Тема: «#theme»] \
    #if(variant != "") {
      text(size: 12pt)[Вариант № #variant]
    }
    
  ]

  v(4cm)

  align(right)[
    #block(width: 30%, [
      #set align(left)
      #set text(size: 12pt)
      *Выполнил:* \
      #for st in students [
        #st \
      ]
      #v(0.5em)
      *Проверил:* \
      #teacher
    ])
  ]

  v(1fr)

  align(center)[
    #text(size: 12pt)[#city #year]
  ]
  
  pagebreak()
}